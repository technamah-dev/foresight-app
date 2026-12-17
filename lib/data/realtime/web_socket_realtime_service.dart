import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter/widgets.dart'
    show AppLifecycleListener, AppLifecycleState, WidgetsBinding;
import 'package:foresight/core/network/api_client.dart';
import 'package:foresight/core/realtime/backoff.dart';
import 'package:foresight/core/realtime/throttle.dart';
import 'package:foresight/core/security/app_check_service.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:foresight/core/utils/logger.dart';
import 'package:foresight/core/utils/validators.dart';
import 'package:foresight/data/models/market_tick.dart';
import 'package:foresight/data/realtime/realtime_message.dart';
import 'package:foresight/data/realtime/realtime_service.dart';
import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// One open socket, as the realtime service uses it.
abstract interface class RealtimeSocket {
  /// Incoming frames: a `String` for text, a `List<int>` for binary. Ends
  /// when the socket closes.
  Stream<Object?> get frames;

  void send(String frame);

  Future<void> close();
}

/// Opens a socket to [url], sending [headers] with the upgrade request.
/// Throws [RealtimeConnectException] when it cannot.
typedef RealtimeConnector = Future<RealtimeSocket> Function(
  Uri url,
  Map<String, String> headers,
);

/// The socket could not be opened. [statusCode] is the HTTP status of a
/// refused upgrade, such as 503 while the server has realtime turned off.
final class RealtimeConnectException implements Exception {
  const RealtimeConnectException([this.statusCode]);

  final int? statusCode;

  @override
  String toString() => 'RealtimeConnectException($statusCode)';
}

/// dart:io's WebSocket over [createHttpClient], the pinned client, so the
/// upgrade request is pinned like every API call. Pings find dead
/// connections.
RealtimeConnector ioRealtimeConnector(
  HttpClient Function() createHttpClient, {
  Duration connectTimeout = const Duration(seconds: 10),
  Duration pingInterval = const Duration(seconds: 20),
}) => (url, headers) async {
  final client = createHttpClient();
  final channel = IOWebSocketChannel.connect(
    url,
    headers: headers,
    customClient: client,
    connectTimeout: connectTimeout,
    pingInterval: pingInterval,
  );
  try {
    await channel.ready;
  } on Object catch (error) {
    client.close(force: true);
    final cause = error is WebSocketChannelException ? error.inner : error;
    throw RealtimeConnectException(
      cause is WebSocketException ? cause.httpStatusCode : null,
    );
  } finally {
    // The upgraded connection now belongs to the socket; the client holds
    // nothing more.
    client.close();
  }
  return _ChannelSocket(channel);
};

final class _ChannelSocket implements RealtimeSocket {
  _ChannelSocket(this._channel);

  final WebSocketChannel _channel;

  @override
  Stream<Object?> get frames => _channel.stream;

  @override
  void send(String frame) => _channel.sink.add(frame);

  @override
  Future<void> close() => _channel.sink.close(WebSocketStatus.normalClosure);
}

/// Live prices from the BFF's `/v1/ws` (Sprint 3 spec, Realtime).
///
/// One socket, opened when the first ticker is wanted and closed 10 s after
/// the last one is dropped, and whenever the app leaves the foreground or the
/// user signs out. Lost connections come back with jittered backoff, and
/// every wanted ticker is subscribed again.
final class WebSocketRealtimeService implements RealtimeService {
  WebSocketRealtimeService({
    required this._url,
    required this._connect,
    required this._tokens,
    required Stream<SessionEvent> sessionEvents,
    required this._appCheck,
    this._requireAppCheck = kReleaseMode,
    this._logger = const SilentLogger(),
    Backoff? backoff,
  }) : _backoff = backoff ?? Backoff() {
    _sessionEvents = sessionEvents.listen(_onSessionEvent);
  }

  /// At most 4 updates a second per market.
  static const throttleInterval = Duration(milliseconds: 250);

  /// How long the socket stays open with nothing subscribed.
  static const idleTimeout = Duration(seconds: 10);

  /// The wait after the server says realtime is off (503).
  static const unavailableRetry = Duration(minutes: 2);

  /// A token that expires sooner is refreshed before connecting.
  static const tokenLeeway = Duration(seconds: 60);

  final Uri _url;
  final RealtimeConnector _connect;
  final TokenProvider _tokens;
  final AppCheckService _appCheck;
  final bool _requireAppCheck;
  final AppLogger _logger;
  final Backoff _backoff;
  late final StreamSubscription<SessionEvent> _sessionEvents;

  final Map<String, StreamController<MarketTick>> _controllers =
      <String, StreamController<MarketTick>>{};
  final Map<String, LatestThrottle<MarketTick>> _throttles =
      <String, LatestThrottle<MarketTick>>{};

  /// Tickers with at least one listener.
  final Set<String> _wanted = <String>{};
  final StreamController<RealtimeStatus> _statusChanges =
      StreamController<RealtimeStatus>.broadcast();

  RealtimeStatus _status = RealtimeStatus.offline;
  RealtimeSocket? _socket;
  StreamSubscription<Object?>? _frames;

  /// Changes whenever a connection or attempt starts or ends, so the late
  /// callbacks of an old one do nothing.
  int _connection = 0;
  bool _connecting = false;

  /// Whether the current connection has had a valid message.
  bool _heard = false;
  bool _foreground = true;
  bool _disposed = false;
  Timer? _retry;
  Timer? _idle;
  AppLifecycleListener? _lifecycle;

  @override
  RealtimeStatus get status => _status;

  @override
  Stream<RealtimeStatus> get statusChanges => _statusChanges.stream;

  /// Follows the app's lifecycle. Needs the Flutter binding; tests call
  /// [handleLifecycle] instead.
  void start() {
    _lifecycle?.dispose();
    _lifecycle = AppLifecycleListener(onStateChange: handleLifecycle);
    if (WidgetsBinding.instance.lifecycleState case final state?) {
      handleLifecycle(state);
    }
  }

  @override
  Stream<MarketTick> ticker(String ticker) {
    if (_disposed || !Validators.isMarketTicker(ticker)) {
      return const Stream<MarketTick>.empty();
    }
    return _controllers
        .putIfAbsent(
          ticker,
          () => StreamController<MarketTick>.broadcast(
            onListen: () => _want(ticker),
            onCancel: () => _drop(ticker),
          ),
        )
        .stream;
  }

  void handleLifecycle(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        if (_foreground) return;
        _foreground = true;
        _backoff.reset();
        _connectIfWanted();
      case AppLifecycleState.hidden ||
          AppLifecycleState.paused ||
          AppLifecycleState.detached:
        if (!_foreground) return;
        _foreground = false;
        _stop();
      case AppLifecycleState.inactive:
        // Transient (a system sheet, the app switcher): keep the socket.
        break;
    }
  }

  /// Closes the socket and every stream. Nothing waits on a cancel, so it
  /// also finishes under fake time.
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _stop();
    _idle?.cancel();
    _idle = null;
    _lifecycle?.dispose();
    _lifecycle = null;
    _quietly(_sessionEvents.cancel());
    final controllers = _controllers.values.toList();
    _controllers.clear();
    await Future.wait(<Future<void>>[
      for (final controller in controllers) controller.close(),
      _statusChanges.close(),
    ]);
  }

  void _want(String ticker) {
    if (_disposed) return;
    _wanted.add(ticker);
    _idle?.cancel();
    _idle = null;
    final socket = _socket;
    if (socket == null) {
      _connectIfWanted();
    } else {
      _send(socket, RealtimeMessage.subscribe(<String>[ticker]));
    }
  }

  void _drop(String ticker) {
    if (_disposed) return;
    _wanted.remove(ticker);
    _throttles.remove(ticker)?.cancel();
    final socket = _socket;
    if (socket != null) {
      _send(socket, RealtimeMessage.unsubscribe(<String>[ticker]));
    }
    if (_wanted.isEmpty) {
      _idle?.cancel();
      _idle = Timer(idleTimeout, _closeIdle);
    }
  }

  bool get _mayConnect => !_disposed && _foreground && _wanted.isNotEmpty;

  void _connectIfWanted() {
    if (!_mayConnect || _socket != null || _connecting || _retry != null) {
      return;
    }
    unawaited(_open());
  }

  Future<void> _open() async {
    final connection = ++_connection;
    _connecting = true;
    _setStatus(RealtimeStatus.connecting);
    final RealtimeSocket socket;
    try {
      final headers = await _headers();
      if (headers == null) {
        // Signed out: the next sign-in connects again.
        if (connection == _connection) {
          _connecting = false;
          _setStatus(RealtimeStatus.offline);
        }
        return;
      }
      if (connection != _connection) return;
      socket = await _connect(_url, headers);
    } on Object catch (error) {
      if (connection == _connection) {
        _connecting = false;
        _failed(error);
      }
      return;
    }
    if (connection != _connection) {
      // Stopped while connecting.
      _quietly(socket.close());
      return;
    }
    _connecting = false;
    _socket = socket;
    _heard = false;
    _frames = socket.frames.listen(
      _onFrame,
      onError: (Object _) => _lost(connection),
      onDone: () => _lost(connection),
      cancelOnError: true,
    );
    _send(socket, RealtimeMessage.subscribe(_wanted));
  }

  /// The upgrade headers: the access token and the App Check token, never
  /// in the URL. Null when signed out.
  Future<Map<String, String>?> _headers() async {
    if (_tokens.accessToken == null) return null;
    if (_tokens.accessTokenExpiresWithin(tokenLeeway) &&
        !await _tokens.refreshTokens()) {
      // A refused refresh signs the user out; anything else is worth another
      // try later.
      if (_tokens.accessToken == null) return null;
      throw const RealtimeConnectException();
    }
    final token = _tokens.accessToken;
    if (token == null) return null;
    final appCheck = await _appCheck.getToken();
    if (_requireAppCheck && (appCheck == null || appCheck.trim().isEmpty)) {
      throw const RealtimeConnectException();
    }
    return <String, String>{
      ApiHeaders.authorization: 'Bearer $token',
      ApiHeaders.appCheck: ?appCheck,
    };
  }

  void _onFrame(Object? frame) {
    final message = RealtimeMessage.parse(frame);
    if (message == null) {
      // Its content is never logged.
      _logger.debug('realtime: dropped a frame');
      return;
    }
    if (!_heard) {
      _heard = true;
      _backoff.reset();
      _setStatus(RealtimeStatus.live);
    }
    switch (message) {
      case TickerMessage(:final tick):
        if (_wanted.contains(tick.ticker)) _throttleFor(tick.ticker).add(tick);
      case ErrorMessage(:final code):
        _logger.warning('realtime: server error $code');
      case SubscribedMessage() || UnsubscribedMessage():
        break;
    }
  }

  LatestThrottle<MarketTick> _throttleFor(String ticker) =>
      _throttles.putIfAbsent(
        ticker,
        () => LatestThrottle<MarketTick>(throttleInterval, (tick) {
          final controller = _controllers[ticker];
          if (controller != null && controller.hasListener) {
            controller.add(tick);
          }
        }),
      );

  void _send(RealtimeSocket socket, List<String> frames) {
    try {
      frames.forEach(socket.send);
    } on Object catch (error) {
      _logger.info('realtime: send failed: ${error.runtimeType}');
      _lost(_connection);
    }
  }

  void _lost(int connection) {
    if (connection != _connection) return;
    _closeSocket();
    _failed(null);
  }

  /// Offline; tries again after a backoff while still wanted.
  void _failed(Object? error) {
    _setStatus(RealtimeStatus.offline);
    if (error != null) {
      _logger.info(
        'realtime: could not connect: ${switch (error) {
          RealtimeConnectException(:final statusCode) => 'status $statusCode',
          _ => error.runtimeType,
        }}',
      );
    }
    if (!_mayConnect || _retry != null) return;
    final unavailable =
        error is RealtimeConnectException && error.statusCode == 503;
    _retry = Timer(unavailable ? unavailableRetry : _backoff.next(), () {
      _retry = null;
      _connectIfWanted();
    });
  }

  void _closeSocket() {
    _connection++;
    _connecting = false;
    final cancelled = _frames?.cancel();
    _frames = null;
    if (cancelled != null) _quietly(cancelled);
    final socket = _socket;
    _socket = null;
    if (socket != null) _quietly(socket.close());
    for (final throttle in _throttles.values) {
      throttle.cancel();
    }
    _throttles.clear();
  }

  /// Closes the socket and forgets any retry: background, idle, sign-out.
  void _stop() {
    _closeSocket();
    _retry?.cancel();
    _retry = null;
    _setStatus(RealtimeStatus.offline);
  }

  void _closeIdle() {
    _idle = null;
    if (_wanted.isEmpty) _stop();
  }

  void _onSessionEvent(SessionEvent event) {
    switch (event) {
      case SessionEvent.signedIn:
        _retry?.cancel();
        _retry = null;
        _backoff.reset();
        _connectIfWanted();
      case SessionEvent.signedOut || SessionEvent.expired:
        _stop();
    }
  }

  void _setStatus(RealtimeStatus status) {
    if (_status == status) return;
    _status = status;
    if (!_statusChanges.isClosed) _statusChanges.add(status);
  }

  static void _quietly(Future<void> future) =>
      unawaited(future.then<void>((_) {}, onError: (Object _) {}));
}

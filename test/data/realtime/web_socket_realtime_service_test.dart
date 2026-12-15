import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:fake_async/fake_async.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/realtime/backoff.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:foresight/core/utils/logger.dart';
import 'package:foresight/data/models/market_tick.dart';
import 'package:foresight/data/models/price.dart';
import 'package:foresight/data/realtime/realtime_service.dart';
import 'package:foresight/data/realtime/web_socket_realtime_service.dart';

import '../../helpers/app_lifecycle.dart';
import '../../helpers/fake_app_check_service.dart';
import '../../helpers/fake_session_manager.dart';
import '../../helpers/recording_logger.dart';

final Uri _url = Uri.parse('wss://api.example.test/v1/ws');
const _subscribed = '{"type":"subscribed","tickers":[]}';

String _tick(String ticker, String lastPrice) => jsonEncode(<String, Object?>{
  'type': 'ticker',
  'ticker': ticker,
  'lastPrice': lastPrice,
});

class _FakeSocket implements RealtimeSocket {
  final StreamController<Object?> _incoming = StreamController<Object?>();
  final List<String> sent = <String>[];
  bool closed = false;
  bool failSend = false;

  List<Object?> get sentJson => sent.map(jsonDecode).toList();

  @override
  Stream<Object?> get frames => _incoming.stream;

  @override
  void send(String frame) {
    if (failSend) throw const SocketException('broken pipe');
    sent.add(frame);
  }

  @override
  Future<void> close() async => closed = true;

  void receive(Object? frame) => _incoming.add(frame);

  /// The server closed the connection.
  void drop() => unawaited(_incoming.close());

  void fail() => _incoming.addError(const SocketException('reset'));
}

/// Opens fake sockets and records every attempt.
class _Server {
  final List<({Uri url, Map<String, String> headers})> attempts =
      <({Uri url, Map<String, String> headers})>[];
  final List<_FakeSocket> sockets = <_FakeSocket>[];

  /// Thrown by the next attempts while set.
  Exception? refuse;

  /// When set, attempts wait for it.
  Completer<void>? gate;

  _FakeSocket get socket => sockets.last;

  Future<RealtimeSocket> connect(Uri url, Map<String, String> headers) async {
    attempts.add((url: url, headers: headers));
    await gate?.future;
    final refusal = refuse;
    if (refusal != null) throw refusal;
    final socket = _FakeSocket();
    sockets.add(socket);
    return socket;
  }
}

/// Always draws 0, so every wait is the 250 ms floor.
class _Zero implements Random {
  @override
  int nextInt(int max) => 0;

  @override
  double nextDouble() => 0;

  @override
  bool nextBool() => false;
}

const _floor = Duration(milliseconds: 250);

void main() {
  late _Server server;
  late FakeSessionManager session;
  late FakeAppCheckService appCheck;
  late RecordingLogger logger;

  setUp(() {
    server = _Server();
    session = FakeSessionManager(
      accessToken: 'access-1',
      isAuthenticated: true,
    );
    appCheck = FakeAppCheckService(token: 'app-check-token');
    logger = RecordingLogger();
  });

  WebSocketRealtimeService build({
    Backoff? backoff,
    bool requireAppCheck = false,
  }) => WebSocketRealtimeService(
    url: _url,
    connect: server.connect,
    tokens: session,
    sessionEvents: session.events,
    appCheck: appCheck,
    requireAppCheck: requireAppCheck,
    logger: logger,
    backoff: backoff ?? Backoff(random: _Zero()),
  );

  /// A service with 'A' wanted and its socket answering.
  ({WebSocketRealtimeService service, _FakeSocket socket}) live(
    FakeAsync async, {
    List<MarketTick>? ticks,
    Backoff? backoff,
  }) {
    final service = build(backoff: backoff);
    service.ticker('A').listen(ticks?.add);
    async.flushMicrotasks();
    final socket = server.socket..receive(_subscribed);
    async.flushMicrotasks();
    expect(service.status, RealtimeStatus.live);
    return (service: service, socket: socket);
  }

  test('opens nothing until a ticker is wanted, then goes live', () {
    fakeAsync((async) {
      final service = build();
      final statuses = <RealtimeStatus>[];
      service.statusChanges.listen(statuses.add);
      async.elapse(const Duration(minutes: 1));
      expect(server.attempts, isEmpty);
      expect(service.status, RealtimeStatus.offline);

      service.ticker('A').listen(null);
      expect(service.status, RealtimeStatus.connecting);
      async.flushMicrotasks();
      expect(server.socket.sentJson, <Object?>[
        <String, Object?>{
          'op': 'subscribe',
          'tickers': <String>['A'],
        },
      ]);
      expect(service.status, RealtimeStatus.connecting);

      server.socket.receive(_subscribed);
      async.flushMicrotasks();
      expect(service.status, RealtimeStatus.live);
      expect(statuses, <RealtimeStatus>[
        RealtimeStatus.connecting,
        RealtimeStatus.live,
      ]);
    });
  });

  test('the upgrade carries both tokens as headers, never in the URL', () {
    fakeAsync((async) {
      build().ticker('A').listen(null);
      async.flushMicrotasks();

      final attempt = server.attempts.single;
      expect(attempt.url, _url);
      expect(attempt.url.hasQuery, isFalse);
      expect(attempt.headers, <String, String>{
        'Authorization': 'Bearer access-1',
        'X-Firebase-AppCheck': 'app-check-token',
      });

      appCheck.token = null;
      build().ticker('B').listen(null);
      async.flushMicrotasks();
      expect(server.attempts.last.headers, <String, String>{
        'Authorization': 'Bearer access-1',
      });
      expect(logger.lines.join('\n'), isNot(contains('access-1')));
      expect(logger.lines.join('\n'), isNot(contains('app-check-token')));
    });
  });

  test('release policy skips the upgrade without attestation', () {
    fakeAsync((async) {
      appCheck.token = null;
      final service = build(requireAppCheck: true);
      service.ticker('A').listen(null);
      async.flushMicrotasks();
      expect(server.attempts, isEmpty);
      unawaited(service.dispose());
    });
  });

  test('the first listener subscribes and the last cancel unsubscribes', () {
    fakeAsync((async) {
      final service = build();
      final first = service.ticker('A').listen(null);
      final second = service.ticker('A').listen(null);
      async.flushMicrotasks();
      final socket = server.socket;
      expect(socket.sent, hasLength(1));

      unawaited(first.cancel());
      service.ticker('B').listen(null);
      async.flushMicrotasks();
      expect(socket.sentJson, <Object?>[
        <String, Object?>{
          'op': 'subscribe',
          'tickers': <String>['A'],
        },
        <String, Object?>{
          'op': 'subscribe',
          'tickers': <String>['B'],
        },
      ]);

      unawaited(second.cancel());
      async.flushMicrotasks();
      expect(socket.sentJson.last, <String, Object?>{
        'op': 'unsubscribe',
        'tickers': <String>['A'],
      });
      expect(server.attempts, hasLength(1));
    });
  });

  test('ticks reach every listener, at most 4 a second, latest wins', () {
    fakeAsync((async) {
      final ticks = <MarketTick>[];
      final other = <MarketTick>[];
      final (:service, :socket) = live(async, ticks: ticks);
      service.ticker('A').listen(other.add);

      for (var cents = 40; cents < 50; cents++) {
        socket.receive(_tick('A', '0.$cents'));
      }
      async.flushMicrotasks();
      expect(ticks.map((tick) => tick.lastPrice), <Price>[Price(4000)]);

      async.elapse(WebSocketRealtimeService.throttleInterval);
      expect(ticks.map((tick) => tick.lastPrice), <Price>[
        Price(4000),
        Price(4900),
      ]);
      expect(other, ticks);
    });
  });

  test('drops oversized, binary and malformed frames, and other tickers', () {
    fakeAsync((async) {
      final ticks = <MarketTick>[];
      final (:service, :socket) = live(async, ticks: ticks);

      socket
        ..receive(_tick('OTHER', '0.5'))
        ..receive('{"type":"ticker","ticker":"A","pad":"${'x' * 5000}"}')
        ..receive(utf8.encode(_tick('A', '0.5')))
        ..receive('{"type":"ticker","ticker":"A","lastPrice":"2"}')
        ..receive('not json');
      async.elapse(const Duration(seconds: 1));

      expect(ticks, isEmpty);
      expect(service.status, RealtimeStatus.live);
      expect(logger.lines.join('\n'), isNot(contains('xxxx')));
      expect(logger.lines.join('\n'), isNot(contains('not json')));
    });
  });

  test('a lost connection comes back after a backoff, every ticker again', () {
    fakeAsync((async) {
      final service = build();
      service.ticker('A').listen(null);
      service.ticker('B').listen(null);
      async.flushMicrotasks();
      expect(server.socket.sentJson, <Object?>[
        <String, Object?>{
          'op': 'subscribe',
          'tickers': <String>['A', 'B'],
        },
      ]);

      server.socket.drop();
      async.flushMicrotasks();
      expect(service.status, RealtimeStatus.offline);
      async.elapse(_floor - const Duration(milliseconds: 1));
      expect(server.attempts, hasLength(1));

      async.elapse(const Duration(milliseconds: 1));
      expect(server.attempts, hasLength(2));
      expect(server.socket.sentJson, <Object?>[
        <String, Object?>{
          'op': 'subscribe',
          'tickers': <String>['A', 'B'],
        },
      ]);

      server.socket.fail();
      async.flushMicrotasks();
      expect(service.status, RealtimeStatus.offline);
      async.elapse(_floor);
      expect(server.attempts, hasLength(3));
    });
  });

  test('the backoff grows while attempts fail, and a message resets it', () {
    fakeAsync((async) {
      final backoff = Backoff(random: Random(5));
      final twin = Backoff(random: Random(5));
      server.refuse = const RealtimeConnectException();
      final service = build(backoff: backoff);
      service.ticker('A').listen(null);
      async.flushMicrotasks();

      for (var n = 1; n <= 6; n++) {
        final wait = twin.next();
        async.elapse(wait - const Duration(milliseconds: 1));
        expect(server.attempts, hasLength(n));
        async.elapse(const Duration(milliseconds: 1));
        expect(server.attempts, hasLength(n + 1));
      }
      expect(backoff.attempt, 7);
      expect(service.status, RealtimeStatus.offline);

      server.refuse = null;
      async.elapse(twin.next());
      expect(server.attempts, hasLength(8));
      expect(backoff.attempt, 7, reason: 'connecting alone resets nothing');

      server.socket.receive(_subscribed);
      async.flushMicrotasks();
      expect(backoff.attempt, 0);
      expect(service.status, RealtimeStatus.live);
    });
  });

  test('a 503 waits two minutes before trying again', () {
    fakeAsync((async) {
      server.refuse = const RealtimeConnectException(503);
      final service = build();
      service.ticker('A').listen(null);
      async.flushMicrotasks();
      expect(service.status, RealtimeStatus.offline);

      async.elapse(const Duration(minutes: 1, seconds: 59));
      expect(server.attempts, hasLength(1));
      async.elapse(const Duration(seconds: 1));
      expect(server.attempts, hasLength(2));
      expect(
        logger.messagesAt(LogLevel.info).first,
        'realtime: could not connect: status 503',
      );
    });
  });

  test('any other failure is logged by type only', () {
    fakeAsync((async) {
      server.refuse = const SocketException('host secret-host.test');
      build().ticker('A').listen(null);
      async.flushMicrotasks();

      expect(logger.messagesAt(LogLevel.info), <String>[
        'realtime: could not connect: SocketException',
      ]);
    });
  });

  test('closes 10 s after the last listener leaves; reopens on demand', () {
    fakeAsync((async) {
      final service = build();
      final first = service.ticker('A').listen(null);
      async.flushMicrotasks();
      final socket = server.socket;

      unawaited(first.cancel());
      async.elapse(const Duration(seconds: 9));
      expect(socket.closed, isFalse);
      final second = service.ticker('A').listen(null);
      async.elapse(const Duration(seconds: 5));
      expect(socket.closed, isFalse, reason: 'wanted again in time');
      expect(server.attempts, hasLength(1));

      unawaited(second.cancel());
      async.elapse(WebSocketRealtimeService.idleTimeout);
      expect(socket.closed, isTrue);
      expect(service.status, RealtimeStatus.offline);

      service.ticker('B').listen(null);
      async.flushMicrotasks();
      expect(server.attempts, hasLength(2));
    });
  });

  test('the background closes the socket; coming back reconnects', () {
    fakeAsync((async) {
      final (:service, :socket) = live(async);

      service.handleLifecycle(AppLifecycleState.inactive);
      expect(socket.closed, isFalse);
      service
        ..handleLifecycle(AppLifecycleState.hidden)
        ..handleLifecycle(AppLifecycleState.paused);
      expect(socket.closed, isTrue);
      expect(service.status, RealtimeStatus.offline);
      async.elapse(const Duration(minutes: 5));
      expect(server.attempts, hasLength(1));

      service.handleLifecycle(AppLifecycleState.resumed);
      async.flushMicrotasks();
      expect(server.attempts, hasLength(2));
      expect(server.socket.sentJson.single, <String, Object?>{
        'op': 'subscribe',
        'tickers': <String>['A'],
      });
      service.handleLifecycle(AppLifecycleState.resumed);
      expect(server.attempts, hasLength(2));
    });
  });

  test('a socket that opens after the app left is closed unused', () {
    fakeAsync((async) {
      server.gate = Completer<void>();
      final service = build();
      service.ticker('A').listen(null);
      async.flushMicrotasks();

      service.handleLifecycle(AppLifecycleState.paused);
      server.gate!.complete();
      async.flushMicrotasks();

      expect(server.socket.closed, isTrue);
      expect(server.socket.sent, isEmpty);
      expect(service.status, RealtimeStatus.offline);
    });
  });

  test('signed out: no socket until the next sign-in', () {
    fakeAsync((async) {
      session.accessToken = null;
      final service = build();
      service.ticker('A').listen(null);
      async.elapse(const Duration(minutes: 5));
      expect(server.attempts, isEmpty);
      expect(service.status, RealtimeStatus.offline);

      session
        ..accessToken = 'access-2'
        ..emit(SessionEvent.signedIn);
      async.flushMicrotasks();

      expect(
        server.attempts.single.headers['Authorization'],
        'Bearer access-2',
      );
    });
  });

  test('signing out or expiring closes the socket for good', () {
    for (final event in <SessionEvent>[
      SessionEvent.signedOut,
      SessionEvent.expired,
    ]) {
      fakeAsync((async) {
        server = _Server();
        final (:service, :socket) = live(async);

        session.emit(event);
        async.flushMicrotasks();

        expect(socket.closed, isTrue, reason: event.name);
        expect(service.status, RealtimeStatus.offline);
        async.elapse(const Duration(minutes: 5));
        expect(server.attempts, hasLength(1));
      });
    }
  });

  test('a token about to expire is refreshed before connecting', () {
    fakeAsync((async) {
      session.expiresSoon = true;
      build().ticker('A').listen(null);
      async.flushMicrotasks();

      expect(session.refreshCalls, 1);
      expect(
        server.attempts.single.headers['Authorization'],
        'Bearer refreshed-access-token',
      );
    });
  });

  test('a failed refresh tries again later; a refused one waits', () {
    fakeAsync((async) {
      session
        ..expiresSoon = true
        ..refreshResult = false;
      final service = build();
      service.ticker('A').listen(null);
      async.flushMicrotasks();
      expect(server.attempts, isEmpty);
      expect(service.status, RealtimeStatus.offline);

      session.refreshResult = true;
      async.elapse(_floor);
      expect(server.attempts, hasLength(1));
    });

    fakeAsync((async) {
      server = _Server();
      session =
          FakeSessionManager(accessToken: 'access-1', isAuthenticated: true)
            ..expiresSoon = true
            ..refreshResult = false
            ..refreshGate = Completer<void>();
      final service = build();
      service.ticker('A').listen(null);
      async.flushMicrotasks();

      session
        ..accessToken = null
        ..refreshGate!.complete();
      async.elapse(const Duration(minutes: 5));

      expect(server.attempts, isEmpty);
      expect(service.status, RealtimeStatus.offline);
    });
  });

  test('server errors are logged by their code only', () {
    fakeAsync((async) {
      final (service: _, :socket) = live(async);

      socket
        ..receive('{"type":"error","code":"too_many_subscriptions"}')
        ..receive('{"type":"error","code":"secret 42"}');
      async.flushMicrotasks();

      expect(logger.messagesAt(LogLevel.warning), <String>[
        'realtime: server error too_many_subscriptions',
        'realtime: server error unknown',
      ]);
    });
  });

  test('a failed send is a lost connection', () {
    fakeAsync((async) {
      final (:service, :socket) = live(async);
      socket.failSend = true;

      service.ticker('B').listen(null);
      async.flushMicrotasks();

      expect(socket.closed, isTrue);
      expect(service.status, RealtimeStatus.offline);
      expect(logger.messagesAt(LogLevel.info), <String>[
        'realtime: send failed: SocketException',
      ]);
      async.elapse(_floor);
      expect(server.attempts, hasLength(2));
      expect(server.socket.sentJson.single, <String, Object?>{
        'op': 'subscribe',
        'tickers': <String>['A', 'B'],
      });
    });
  });

  test('a ticker the server could not accept never subscribes', () {
    fakeAsync((async) {
      var done = false;
      build().ticker('bad ticker').listen(null, onDone: () => done = true);
      async.flushMicrotasks();

      expect(done, isTrue);
      expect(server.attempts, isEmpty);
    });
  });

  test('dispose closes everything and leaves no timer', () {
    fakeAsync((async) {
      final (:service, :socket) = live(async);
      var tickerDone = false;
      var statusDone = false;
      service.ticker('A').listen(null, onDone: () => tickerDone = true);
      service.statusChanges.listen(null, onDone: () => statusDone = true);
      socket
        ..receive(_tick('A', '0.4'))
        ..receive(_tick('A', '0.5'));
      async.flushMicrotasks();

      unawaited(service.dispose());
      async.flushMicrotasks();

      expect(socket.closed, isTrue);
      expect(tickerDone, isTrue);
      expect(statusDone, isTrue);
      expect(service.status, RealtimeStatus.offline);
      expect(async.pendingTimers, isEmpty);

      var lateDone = false;
      service.ticker('A').listen(null, onDone: () => lateDone = true);
      service.handleLifecycle(AppLifecycleState.resumed);
      session.emit(SessionEvent.signedIn);
      unawaited(service.dispose());
      async.flushMicrotasks();
      expect(lateDone, isTrue);
      expect(server.attempts, hasLength(1));
    });
  });

  testWidgets('starting while paused defers connection until resume', (
    tester,
  ) async {
    background(tester);
    final service = build()..start();
    final subscription = service.ticker('A').listen(null);
    await tester.pump(const Duration(minutes: 1));
    expect(server.attempts, isEmpty);
    foreground(tester);
    await tester.pump();
    expect(server.attempts, hasLength(1));
    unawaited(subscription.cancel());
    unawaited(service.dispose());
    await tester.pump();
  });

  testWidgets('follows the real app lifecycle', (tester) async {
    final service = build()
      ..start()
      ..start();
    final subscription = service.ticker('A').listen(null);
    await tester.pump();
    final socket = server.socket;

    <AppLifecycleState>[
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ].forEach(tester.binding.handleAppLifecycleStateChanged);
    expect(socket.closed, isTrue);
    <AppLifecycleState>[
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ].forEach(tester.binding.handleAppLifecycleStateChanged);
    await tester.pump();
    expect(server.attempts, hasLength(2));

    // A cancel's future belongs to the root zone: awaiting it here would
    // stall the fake clock.
    unawaited(subscription.cancel());
    unawaited(service.dispose());
    await tester.pump();
    expect(service.status, RealtimeStatus.offline);
  });
}

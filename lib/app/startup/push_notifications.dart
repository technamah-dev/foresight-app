import 'dart:async';

import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/core/services/dialog_service.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/core/services/push_service.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/models/device.dart';
import 'package:foresight/data/repositories/alerts_repository.dart';

/// Sends the push token to `POST /devices` after sign-in, at launch with a
/// session, after the user allows notifications, and whenever the token
/// changes (Sprint 5 spec §4). Without permission it sends nothing.
final class DeviceRegistration {
  DeviceRegistration({
    required this._session,
    required this._push,
    required this._alerts,
    required this._platform,
  });

  final SessionManager _session;
  final PushService _push;
  final AlertsRepository _alerts;
  final DevicePlatform _platform;

  StreamSubscription<SessionEvent>? _events;
  StreamSubscription<String>? _tokens;

  /// The token this session already sent; a new session sends it again.
  String? _sent;
  int _generation = 0;
  Future<void>? _unregistering;
  Future<void>? _running;
  bool _again = false;

  /// Starts listening, and registers a restored session. A second call does
  /// nothing more.
  void start() {
    if (_events != null) return;
    _events = _session.events.listen((event) {
      _generation++;
      _again = false;
      _sent = null;
      if (event == SessionEvent.signedIn) {
        unawaited(register());
      } else {
        _unregistering = _push.unregister();
      }
    });
    _tokens = _push.tokenRefreshes.listen((_) => unawaited(register()));
    if (_session.isAuthenticated) unawaited(register());
  }

  /// Sends the token when signed in and allowed. Never throws.
  Future<void> register() {
    final running = _running;
    if (running != null) {
      _again = true;
      return running;
    }
    return _running = _registerLatest();
  }

  // At most one write at a time. A burst of token refreshes schedules
  // one more read of the current token after the previous write finishes.
  Future<void> _registerLatest() async {
    try {
      do {
        _again = false;
        await _registerOnce();
      } while (_again);
    } finally {
      _running = null;
    }
  }

  Future<void> _registerOnce() async {
    final generation = _generation;
    bool stale() => generation != _generation || !_session.isAuthenticated;
    if (stale()) return;
    // Never register the previous user's token during a fast account switch.
    await _unregistering;
    if (stale() || !await _push.hasPermission()) return;
    if (stale()) return;
    final token = await _push.token();
    if (stale() ||
        token == null ||
        !PushToken.isValid(token) ||
        token == _sent) {
      return;
    }
    final result = await _alerts.registerDevice(
      token: token,
      platform: _platform,
    );
    // A failure is tried again at the next sign-in or token change.
    if (result is Ok<void> && !stale()) _sent = token;
  }

  void dispose() {
    _generation++;
    _again = false;
    _sent = null;
    unawaited(_events?.cancel());
    unawaited(_tokens?.cancel());
    _events = null;
    _tokens = null;
  }
}

/// Opens the market of a tapped alert notification. One that arrives while
/// the app is open shows a message with View. Both wait for a signed-in,
/// onboarded user; otherwise the app opens as usual.
final class PushOpener {
  PushOpener({
    required this._push,
    required this._session,
    required this._navigation,
    required this._dialog,
  });

  final PushService _push;
  final SessionService _session;
  final NavigationService _navigation;
  final DialogService _dialog;

  StreamSubscription<String>? _opened;
  StreamSubscription<String>? _received;

  bool get _canOpen =>
      _session.isAuthenticated && _session.hasAcceptedCurrentDisclosures;

  /// Starts listening. A second call does nothing more.
  void start() {
    _opened ??= _push.openedTickers.listen(_open);
    _received ??= _push.receivedTickers.listen((ticker) {
      if (!_canOpen) return;
      _dialog.showMessageWithAction(
        'push.alert_received',
        actionKey: 'push.view',
        onAction: () => _open(ticker),
      );
    });
  }

  void _open(String ticker) {
    if (_canOpen) unawaited(_navigation.toNamed(Routes.marketDetailOf(ticker)));
  }

  void dispose() {
    unawaited(_opened?.cancel());
    unawaited(_received?.cancel());
    _opened = null;
    _received = null;
  }
}

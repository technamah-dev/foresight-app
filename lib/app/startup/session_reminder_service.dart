import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/core/services/analytics_service.dart';
import 'package:foresight/core/services/dialog_service.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/repositories/limits_repository.dart';

/// The session reminder (Sprint 5 spec §4): while signed in, the app counts
/// its time in the foreground and, every chosen number of minutes, says how
/// long the session has lasted.
abstract interface class SessionReminderService {
  /// The reminder in minutes; null when reminders are off.
  int? get minutes;

  /// Follows what the Limits screen read or saved.
  set minutes(int? value);
}

final class TimedSessionReminderService implements SessionReminderService {
  TimedSessionReminderService({
    required this._session,
    required this._limits,
    required this._dialog,
    required this._navigation,
    required this._analytics,
    DateTime Function()? now,
    // false in tests, which call handleLifecycle directly.
    this._listenToLifecycle = true,
  }) : _now = now ?? DateTime.now;

  /// Away this long or longer, the next visit is a new session (S5-5).
  static const Duration restartAfter = Duration(minutes: 30);

  final SessionManager _session;
  final LimitsRepository _limits;
  final DialogService _dialog;
  final NavigationService _navigation;
  final AnalyticsService _analytics;
  final DateTime Function() _now;
  final bool _listenToLifecycle;

  int? _minutes;
  var _signedIn = false;
  var _inForeground = true;
  var _showing = false;

  /// Bumped on every start and stop, so a late read of the limits is dropped.
  var _loads = 0;

  /// Foreground time before the current stretch.
  Duration _counted = Duration.zero;

  /// When the current foreground stretch began; null while away.
  DateTime? _since;
  DateTime? _awaySince;

  /// The session time of the last reminder, so none is shown twice.
  Duration _lastReminder = Duration.zero;
  Timer? _timer;
  StreamSubscription<SessionEvent>? _events;
  AppLifecycleListener? _lifecycle;

  @override
  int? get minutes => _minutes;

  @override
  set minutes(int? value) {
    _minutes = value != null && value > 0 ? value : null;
    _schedule();
  }

  /// The session's time in the foreground so far.
  Duration get elapsed {
    final since = _since;
    if (since == null) return _counted;
    final stretch = _now().difference(since);
    // A clock set back during the stretch adds nothing.
    return stretch.isNegative ? _counted : _counted + stretch;
  }

  /// Follows sign-in and sign-out, and starts counting when a session was
  /// restored. Call once at startup. Never throws.
  Future<void> init() async {
    _events ??= _session.events.listen((event) {
      switch (event) {
        case SessionEvent.signedIn:
          unawaited(_start());
        case SessionEvent.signedOut || SessionEvent.expired:
          _stop();
      }
    });
    if (_session.isAuthenticated) await _start();
  }

  /// Stops counting and listening.
  void dispose() {
    _stop();
    unawaited(_events?.cancel());
    _events = null;
  }

  /// Pauses the count in the background. Back after [restartAfter] or more,
  /// the count starts again.
  void handleLifecycle(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.hidden || AppLifecycleState.paused:
        // Hidden is followed by paused: keep the first.
        if (!_inForeground) return;
        _inForeground = false;
        if (!_signedIn) return;
        _counted = elapsed;
        _since = null;
        _awaySince = _now();
        _cancelTimer();
      case AppLifecycleState.resumed:
        if (_inForeground) return;
        _inForeground = true;
        if (!_signedIn) return;
        final away = _awaySince;
        _awaySince = null;
        if (away != null && _now().difference(away) >= restartAfter) {
          _counted = Duration.zero;
          _lastReminder = Duration.zero;
        }
        _since = _now();
        _schedule();
      case AppLifecycleState.inactive || AppLifecycleState.detached:
        // The notification shade and system dialogs keep the count going.
        break;
    }
  }

  // Signing in happens in the foreground, and so does a launch that restores
  // a session.
  Future<void> _start() async {
    _reset();
    _signedIn = true;
    _inForeground = true;
    _since = _now();
    if (_listenToLifecycle) {
      _lifecycle ??= AppLifecycleListener(onStateChange: handleLifecycle);
    }
    final load = ++_loads;
    final result = await _limits.limits();
    if (load != _loads) return;
    // Unread limits leave the reminder off until the Limits screen reads them.
    if (result case Ok(:final value)) minutes = value.sessionReminderMinutes;
  }

  void _stop() {
    _loads++;
    _reset();
    _signedIn = false;
    _minutes = null;
    _lifecycle?.dispose();
    _lifecycle = null;
  }

  void _reset() {
    _cancelTimer();
    _counted = Duration.zero;
    _lastReminder = Duration.zero;
    _since = null;
    _awaySince = null;
  }

  void _schedule() {
    _cancelTimer();
    final minutes = _minutes;
    if (minutes == null || !_signedIn || _since == null) return;
    final every = Duration(minutes: minutes);
    final now = elapsed;
    final from = now > _lastReminder ? now : _lastReminder;
    final next = every * (from.inMicroseconds ~/ every.inMicroseconds + 1);
    _timer = Timer(next - now, () => _remind(next));
  }

  void _remind(Duration at) {
    _timer = null;
    _lastReminder = at;
    unawaited(_show(at.inMinutes));
    _schedule();
  }

  Future<void> _show(int minutes) async {
    // A reminder still open is not stacked with the next.
    if (_showing) return;
    _showing = true;
    _analytics.track(SessionReminderShown(minutes: minutes));
    final openSettings = await _dialog.confirm(
      titleKey: 'session_reminder.title',
      messageKey: minutes == 1
          ? 'session_reminder.message_one'
          : 'session_reminder.message',
      messageParams: <String, String>{'minutes': '$minutes'},
      confirmKey: 'session_reminder.settings',
      cancelKey: 'common.ok',
    );
    _showing = false;
    if (openSettings && _signedIn) {
      unawaited(_navigation.toNamed(Routes.limits));
    }
  }

  void _cancelTimer() {
    _timer?.cancel();
    _timer = null;
  }
}

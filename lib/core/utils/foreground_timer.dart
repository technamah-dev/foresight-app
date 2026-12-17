import 'dart:async';

import 'package:flutter/widgets.dart';

/// A binding may not have received its first lifecycle message yet.
bool get inForeground => switch (WidgetsBinding.instance.lifecycleState) {
  null || AppLifecycleState.resumed => true,
  _ => false,
};

/// Runs only while the app is active and not paused. Restarting with a full
/// interval avoids replaying missed ticks or racing a socket reconnect on
/// resume.
///
/// A screen pauses it while another page covers it (Sprint 19 spec U1).
final class ForegroundTimer {
  ForegroundTimer(this._interval, this._tick) {
    _listener = AppLifecycleListener(onStateChange: (_) => _sync());
    _sync();
  }

  final Duration _interval;
  final VoidCallback _tick;
  AppLifecycleListener? _listener;
  Timer? _timer;

  /// Sends nothing; only notes when a full interval has passed.
  Timer? _pausedFor;
  bool _paused = false;
  bool _due = false;

  bool get isActive => _timer != null;

  bool get isPaused => _paused;

  /// Stops ticking until [resume]. Pausing twice changes nothing.
  void pause() {
    if (_paused || _listener == null) return;
    _paused = true;
    _due = false;
    _pausedFor = Timer(_interval, () => _due = true);
    _sync();
  }

  /// Ticks again on a full interval. If a full interval passed while paused,
  /// ticks once at once, so data that went out of date is read again; a
  /// shorter pause costs no tick.
  void resume() {
    if (!_paused) return;
    _paused = false;
    _pausedFor?.cancel();
    _pausedFor = null;
    final due = _due;
    _due = false;
    _sync();
    if (due && _timer != null) _tick();
  }

  void _sync() {
    if (inForeground && _listener != null && !_paused) {
      _timer ??= Timer.periodic(_interval, (_) => _tick());
    } else {
      _timer?.cancel();
      _timer = null;
    }
  }

  void cancel() {
    _listener?.dispose();
    _listener = null;
    _timer?.cancel();
    _timer = null;
    _pausedFor?.cancel();
    _pausedFor = null;
  }
}

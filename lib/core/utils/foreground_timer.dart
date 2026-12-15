import 'dart:async';

import 'package:flutter/widgets.dart';

/// A binding may not have received its first lifecycle message yet.
bool get inForeground => switch (WidgetsBinding.instance.lifecycleState) {
  null || AppLifecycleState.resumed => true,
  _ => false,
};

/// Runs only while the app is active. Restarting with a full interval avoids
/// replaying missed ticks or racing a socket reconnect on resume.
final class ForegroundTimer {
  ForegroundTimer(this._interval, this._tick) {
    _listener = AppLifecycleListener(onStateChange: (_) => _sync());
    _sync();
  }

  final Duration _interval;
  final VoidCallback _tick;
  AppLifecycleListener? _listener;
  Timer? _timer;

  bool get isActive => _timer != null;

  void _sync() {
    if (inForeground && _listener != null) {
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
  }
}

import 'dart:async';

import 'package:flutter/widgets.dart'
    show AppLifecycleState, WidgetsBinding, WidgetsBindingObserver;
import 'package:foresight/core/security/biometric_service.dart';
import 'package:foresight/core/security/boot_clock.dart';
import 'package:foresight/core/security/secure_storage_service.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:foresight/core/utils/logger.dart';
import 'package:get/get.dart';

/// Locks a signed-in app after inactivity (default 5 minutes) and on a cold
/// start with a restored session. Unlocking needs biometrics or the device
/// passcode. Never locks a signed-out user, and never locks when the device
/// has neither biometrics nor a passcode.
abstract interface class AppLockService {
  /// Observed by the lock overlay.
  RxBool get isLocked;

  bool get isEnabled;

  Duration get timeout;

  /// Reads the settings and locks a restored session if enabled. Call once at
  /// startup, after `SessionManager.restore()`. Never throws.
  Future<void> init();

  /// Shows the system prompt and clears [isLocked] on
  /// [BiometricResult.success], or on [BiometricResult.unavailable] (the
  /// device can no longer authenticate at all). Never throws.
  Future<BiometricResult> unlock();

  /// Persists the setting (the toggle arrives with Profile in Sprint 5).
  Future<void> setEnabled({required bool enabled});

  /// Records when the app went to the background and locks on resume when
  /// [timeout] has passed. The implementation wires itself to the app
  /// lifecycle; tests call this directly.
  void handleLifecycle(AppLifecycleState state);
}

final class DefaultAppLockService
    with WidgetsBindingObserver
    implements AppLockService {
  DefaultAppLockService({
    required this._session,
    required this._biometrics,
    required this._storage,
    this._logger = const SilentLogger(),
    DateTime Function()? now,
    Duration? Function()? bootClock,
    Duration defaultTimeout = const Duration(minutes: 5),
    // false in tests, which call handleLifecycle directly.
    this._listenToLifecycle = true,
  }) : _now = now ?? DateTime.now,
       _bootClock = bootClock ?? readBootClock,
       _timeout = defaultTimeout,
       _defaultTimeout = defaultTimeout;

  final SessionManager _session;
  final BiometricService _biometrics;
  final SecureStorageService _storage;
  final AppLogger _logger;
  final DateTime Function() _now;
  final Duration? Function() _bootClock;
  final Duration _defaultTimeout;
  final bool _listenToLifecycle;

  @override
  final RxBool isLocked = false.obs;

  bool _enabled = true;
  Duration _timeout;
  ({DateTime wall, Duration? boot})? _backgroundedAt;
  StreamSubscription<SessionEvent>? _sessionEvents;
  bool _observing = false;
  Future<BiometricResult>? _unlocking;

  @override
  bool get isEnabled => _enabled;

  @override
  Duration get timeout => _timeout;

  @override
  Future<void> init() async {
    try {
      _enabled = await _readEnabled();
      _timeout = await _readTimeout();
    } on Object catch (error) {
      // read() never throws by contract; keep the safe defaults if it does.
      _logger.warning('app lock settings unreadable: ${error.runtimeType}');
    }
    // A broadcast subscription stops at once; nothing to wait for.
    unawaited(_sessionEvents?.cancel());
    _sessionEvents = _session.events.listen((event) {
      if (event == SessionEvent.signedOut || event == SessionEvent.expired) {
        _enabled = true;
        _timeout = _defaultTimeout;
        _backgroundedAt = null;
        isLocked.value = false;
      }
    });
    if (_listenToLifecycle && !_observing) {
      // Startup registers before the navigator so Back cannot pop a route
      // hidden beneath the lock.
      WidgetsBinding.instance.addObserver(this);
      _observing = true;
    }
    if (await _canLock()) isLocked.value = true;
  }

  @override
  Future<bool> didPopRoute() async => isLocked.value;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) =>
      handleLifecycle(state);

  @override
  void handleLifecycle(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
        // Keep the first timestamp: hidden is followed by paused. A locked
        // app needs no timer, and the unlock prompt itself can pause the app
        // (the Android passcode screen is a separate activity).
        if (!isLocked.value) {
          _backgroundedAt ??= (wall: _now(), boot: _bootClock());
        }
      case AppLifecycleState.resumed:
        final since = _backgroundedAt;
        _backgroundedAt = null;
        if (since != null && _timeoutPassedSince(since)) _lockOnResume();
      case AppLifecycleState.inactive:
      case AppLifecycleState.detached:
        // Inactive alone (notification shade, system dialogs, the biometric
        // prompt itself) never starts the timer.
        break;
    }
  }

  @override
  Future<BiometricResult> unlock() {
    if (!isLocked.value) return Future.value(BiometricResult.success);
    return _unlocking ??= _prompt().whenComplete(() => _unlocking = null);
  }

  @override
  Future<void> setEnabled({required bool enabled}) async {
    try {
      await _storage.write(SecureKey.appLockEnabled, enabled.toString());
    } on Object catch (error) {
      _logger.warning('app lock setting not saved: ${error.runtimeType}');
    }
    _enabled = enabled;
    if (!enabled) {
      _backgroundedAt = null;
      isLocked.value = false;
    }
  }

  /// Cancels the lifecycle listener and the session subscription.
  void dispose() {
    if (_observing) {
      WidgetsBinding.instance.removeObserver(this);
      _observing = false;
    }
    unawaited(_sessionEvents?.cancel());
    _sessionEvents = null;
  }

  Future<BiometricResult> _prompt() async {
    final generation = _session.sessionGeneration;
    BiometricResult result;
    try {
      result = await _biometrics.authenticate(BiometricReason.unlockApp);
    } on Object catch (error) {
      _logger.warning('app unlock failed: ${error.runtimeType}');
      result = BiometricResult.failed;
    }
    if (generation != _session.sessionGeneration) {
      return BiometricResult.cancelled;
    }
    if (result == BiometricResult.success ||
        result == BiometricResult.unavailable) {
      isLocked.value = false;
    }
    return result;
  }

  // Either clock can call for the lock. Anyone holding the phone can set the
  // wall clock back to hide an absence, so a wall clock that went backwards
  // counts as a timeout, and the boot clock, which nobody can set, decides
  // too wherever it can be read.
  bool _timeoutPassedSince(({DateTime wall, Duration? boot}) since) {
    final wallNow = _now();
    if (wallNow.isBefore(since.wall) ||
        wallNow.difference(since.wall) >= _timeout) {
      return true;
    }
    final bootThen = since.boot;
    final bootNow = bootThen == null ? null : _bootClock();
    if (bootThen == null || bootNow == null) return false;
    return bootNow < bootThen || bootNow - bootThen >= _timeout;
  }

  // Locks at once, before the first frame after resume, so the content never
  // flashes; then lifts the lock if the device can no longer authenticate.
  void _lockOnResume() {
    if (!_enabled || !_session.isAuthenticated) return;
    isLocked.value = true;
    unawaited(_unlockIfUnavailable());
  }

  Future<void> _unlockIfUnavailable() async {
    if (!await _isAvailable()) isLocked.value = false;
  }

  Future<bool> _canLock() async =>
      _enabled && _session.isAuthenticated && await _isAvailable();

  Future<bool> _isAvailable() async {
    try {
      return await _biometrics.isAvailable() ?? true;
    } on Object {
      return true;
    }
  }

  Future<bool> _readEnabled() async {
    final value = await _storage.read(SecureKey.appLockEnabled);
    return value != 'false';
  }

  Future<Duration> _readTimeout() async {
    final value = await _storage.read(SecureKey.appLockTimeoutSeconds);
    final seconds = value == null ? null : int.tryParse(value);
    if (seconds == null || seconds <= 0) return _defaultTimeout;
    return Duration(seconds: seconds);
  }
}

import 'dart:async';

import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/foundation.dart';
import 'package:foresight/core/utils/logger.dart';

enum AppCheckStatus {
  /// Not configured on this platform or flavour (iOS until a
  /// GoogleService-Info.plist exists, or Firebase failed to start).
  disabled,

  /// Activated; tokens may still be unavailable (e.g. an unregistered debug
  /// token), in which case [AppCheckService.getToken] returns null.
  active,

  /// Activation threw.
  failed,
}

/// Firebase App Check: Play Integrity in release builds, the debug provider in
/// debug and profile builds. The backend enforces the token; the app only
/// attaches it.
abstract interface class AppCheckService {
  AppCheckStatus get status;

  /// Never throws; a failure sets [status] to [AppCheckStatus.failed].
  Future<void> activate();

  /// The token for the X-Firebase-AppCheck header, or null when disabled or
  /// unavailable. Never throws, never waits longer than 5 seconds. Never log
  /// the token.
  Future<String?> getToken();
}

/// Per-flavour switch, read from `Env`.
final class AppCheckConfig {
  const AppCheckConfig({required this.enabled});

  final bool enabled;
}

/// Thin seam over firebase_app_check so tests need no plugin.
abstract interface class AppCheckGateway {
  Future<void> activate({required bool useDebugProvider});

  Future<String?> getToken();
}

/// Resolves FirebaseAppCheck.instance lazily (inside each call), because the
/// getter throws when Firebase is not initialised.
final class FirebaseAppCheckGateway implements AppCheckGateway {
  const FirebaseAppCheckGateway();

  // Platform one-liners: covered by the manual device check, not unit tests.
  @override
  Future<void> activate({required bool useDebugProvider}) =>
      FirebaseAppCheck.instance.activate(
        providerAndroid: useDebugProvider
            ? const AndroidDebugProvider()
            : const AndroidPlayIntegrityProvider(),
        // Unused until iOS gets a GoogleService-Info.plist.
        providerApple: useDebugProvider
            ? const AppleDebugProvider()
            : const AppleAppAttestWithDeviceCheckFallbackProvider(),
      );

  @override
  Future<String?> getToken() => FirebaseAppCheck.instance.getToken();
}

final class FirebaseAppCheckService implements AppCheckService {
  FirebaseAppCheckService({
    AppCheckGateway gateway = const FirebaseAppCheckGateway(),
    AppLogger logger = const SilentLogger(),
    bool useDebugProvider = !kReleaseMode,
    Duration tokenTimeout = const Duration(seconds: 5),
  }) : _gateway = gateway,
       _logger = logger,
       _useDebugProvider = useDebugProvider,
       _tokenTimeout = tokenTimeout;

  final AppCheckGateway _gateway;
  final AppLogger _logger;
  final bool _useDebugProvider;
  final Duration _tokenTimeout;

  AppCheckStatus _status = AppCheckStatus.disabled;

  @override
  AppCheckStatus get status => _status;

  @override
  Future<void> activate() async {
    try {
      await _gateway.activate(useDebugProvider: _useDebugProvider);
      _status = AppCheckStatus.active;
      _logger.info(
        'app check active (${_useDebugProvider ? 'debug' : 'play integrity'})',
      );
    } on Object catch (error) {
      _status = AppCheckStatus.failed;
      // The type only: plugin messages may carry device details.
      _logger.warning('app check activation failed: ${error.runtimeType}');
    }
  }

  @override
  Future<String?> getToken() async {
    if (_status != AppCheckStatus.active) return null;
    try {
      // Never logged: the token is a credential.
      return await _gateway.getToken().timeout(_tokenTimeout);
    } on TimeoutException {
      _logger.warning('app check token timed out');
      return null;
    } on Object catch (error) {
      _logger.warning('app check token unavailable: ${error.runtimeType}');
      return null;
    }
  }
}

/// iOS (no GoogleService-Info.plist yet), Firebase not started, or App Check
/// switched off for the flavour.
final class DisabledAppCheckService implements AppCheckService {
  const DisabledAppCheckService();

  @override
  AppCheckStatus get status => AppCheckStatus.disabled;

  @override
  Future<void> activate() async {}

  @override
  Future<String?> getToken() async => null;
}

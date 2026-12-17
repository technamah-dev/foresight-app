import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:foresight/core/utils/logger.dart';

/// Starts Firebase where it is configured.
final class FirebaseStartup {
  const FirebaseStartup({
    // Default: Firebase.initializeApp().
    this._initializeApp,
    // Default: defaultTargetPlatform, read when [initialize] runs.
    this._platform,
  });

  final Future<void> Function()? _initializeApp;
  final TargetPlatform? _platform;

  /// Android only (google-services.json per flavour). iOS has no
  /// GoogleService-Info.plist yet, so it returns false without calling
  /// Firebase. Never throws: an exception is logged and returns false.
  Future<bool> initialize({AppLogger logger = const SilentLogger()}) async {
    final platform = _platform ?? defaultTargetPlatform;
    if (platform != TargetPlatform.android) {
      logger.info('firebase not configured for ${platform.name}');
      return false;
    }
    try {
      await (_initializeApp ?? _initializeFirebase)();
      logger.info('firebase ready');
      return true;
    } on Object catch (error) {
      // The type only: plugin messages may carry device details.
      logger.warning('firebase failed to start: ${error.runtimeType}');
      return false;
    }
  }

  static Future<void> _initializeFirebase() => Firebase.initializeApp();
}

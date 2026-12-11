import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:foresight/core/utils/logger.dart';

/// Blocks screenshots and screen recording (FLAG_SECURE) on Android while at
/// least one holder has called [acquire] without a matching [release]. A no-op
/// on other platforms; iOS uses the app-switcher privacy cover instead.
abstract interface class ScreenProtectionService {
  bool get isProtected;

  /// Never throws.
  Future<void> acquire();

  /// Never throws. Extra releases are ignored.
  Future<void> release();
}

/// Talks to `MainActivity` over the `foresight/screen_protection` channel.
final class MethodChannelScreenProtectionService
    implements ScreenProtectionService {
  MethodChannelScreenProtectionService({
    MethodChannel channel = const MethodChannel('foresight/screen_protection'),
    AppLogger logger = const SilentLogger(),
    TargetPlatform? platform,
  }) : _channel = channel,
       _logger = logger,
       _platform = platform ?? defaultTargetPlatform;

  final MethodChannel _channel;
  final AppLogger _logger;
  final TargetPlatform _platform;

  int _holders = 0;

  @override
  bool get isProtected => _holders > 0;

  @override
  Future<void> acquire() async {
    _holders++;
    if (_holders == 1) await _setSecure(enabled: true);
  }

  @override
  Future<void> release() async {
    if (_holders == 0) return;
    _holders--;
    if (_holders == 0) await _setSecure(enabled: false);
  }

  Future<void> _setSecure({required bool enabled}) async {
    if (_platform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod<void>('setSecure', <String, Object?>{
        'enabled': enabled,
      });
    } on Object catch (error) {
      _logger.warning('screen protection failed: ${error.runtimeType}');
    }
  }
}

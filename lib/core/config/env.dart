import 'package:foresight/core/config/flavor.dart';
import 'package:foresight/core/network/certificate_pinning.dart';
import 'package:foresight/core/security/app_check_service.dart';
import 'package:foresight/core/security/rasp_service.dart';

/// Per-flavour configuration. Holds no secrets: partner keys live only on the
/// backend.
final class Env {
  const Env({
    required this.flavor,
    required this.apiBaseUrl,
    required this.wsUrl,
    required this.useMockData,
    required this.pinning,
    required this.appCheck,
    required this.rasp,
    required this.appLockTimeout,
  });

  // Placeholder hosts on the reserved `.invalid` TLD, which never resolves.
  // TODO(backend): use the real API hosts once they are decided.
  //
  // freeRASP stays `notConfigured` until the owner provides its settings
  // (open question Q1):
  // TODO(owner): watcherMail, the Android signing-certificate hashes (debug
  // keystore and Play App Signing key) and, once iOS is in scope, the Apple
  // Team ID.
  factory Env.forFlavor(Flavor flavor) => switch (flavor) {
    Flavor.dev => Env(
      flavor: flavor,
      apiBaseUrl: Uri.parse('https://api.dev.foresight.invalid/v1'),
      wsUrl: Uri.parse('wss://api.dev.foresight.invalid/v1/ws'),
      useMockData: true,
      // Mock data: nothing leaves the device.
      pinning: const PinningConfig.disabled(),
      appCheck: const AppCheckConfig(enabled: true),
      rasp: const RaspConfig(
        androidPackageName: 'com.technamah.foresight.dev',
        iosBundleIds: <String>['com.technamah.foresight.dev'],
      ),
      appLockTimeout: _appLockTimeout,
    ),
    Flavor.staging => Env(
      flavor: flavor,
      apiBaseUrl: Uri.parse('https://api.staging.foresight.invalid/v1'),
      wsUrl: Uri.parse('wss://api.staging.foresight.invalid/v1/ws'),
      useMockData: false,
      // TODO(backend): primary + backup SPKI pins; enforced once both exist.
      pinning: PinningConfig(
        hosts: <String>{'api.staging.foresight.invalid'},
        pins: const <String>{},
      ),
      appCheck: const AppCheckConfig(enabled: true),
      rasp: const RaspConfig(
        androidPackageName: 'com.technamah.foresight.staging',
        iosBundleIds: <String>['com.technamah.foresight.staging'],
      ),
      appLockTimeout: _appLockTimeout,
    ),
    Flavor.prod => Env(
      flavor: flavor,
      apiBaseUrl: Uri.parse('https://api.foresight.invalid/v1'),
      wsUrl: Uri.parse('wss://api.foresight.invalid/v1/ws'),
      useMockData: false,
      // TODO(backend): primary + backup SPKI pins; enforced once both exist.
      pinning: PinningConfig(
        hosts: <String>{'api.foresight.invalid'},
        pins: const <String>{},
      ),
      appCheck: const AppCheckConfig(enabled: true),
      rasp: const RaspConfig(
        androidPackageName: 'com.technamah.foresight',
        iosBundleIds: <String>['com.technamah.foresight'],
      ),
      appLockTimeout: _appLockTimeout,
    ),
  };

  static const _appLockTimeout = Duration(minutes: 5);

  final Flavor flavor;

  /// Our backend-for-frontend, versioned under /v1.
  final Uri apiBaseUrl;

  /// Realtime endpoint of the same backend.
  final Uri wsUrl;

  /// JSON fixtures instead of the network (dev only, until the backend exists).
  final bool useMockData;

  /// Certificate pins for [apiBaseUrl]'s host (and so [wsUrl]'s).
  final PinningConfig pinning;

  final AppCheckConfig appCheck;

  final RaspConfig rasp;

  /// Inactivity before the app lock asks for biometrics or the passcode.
  final Duration appLockTimeout;
}

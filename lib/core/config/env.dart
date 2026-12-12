import 'package:foresight/core/config/flavor.dart';
import 'package:foresight/core/network/certificate_pinning.dart';
import 'package:foresight/core/security/app_check_service.dart';
import 'package:foresight/core/security/rasp_service.dart';

/// Per-flavour configuration. Holds no secrets: partner keys live only on the
/// backend. RevenueCat's public SDK key is not one: it can only read the
/// offering and start a purchase.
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
    required this.revenueCatAndroidKey,
  });

  // Every flavour talks to the staging backend for now (the owner's
  // decision); dev still answers from fixtures and never reaches it.
  // TODO(backend): give prod its own host before release.
  //
  // freeRASP stays `notConfigured` until the owner provides its settings
  // (open question Q1):
  // TODO(owner): watcherMail, the Android signing-certificate hashes (debug
  // keystore and Play App Signing key) and, once iOS is in scope, the Apple
  // Team ID.
  factory Env.forFlavor(Flavor flavor) => switch (flavor) {
    Flavor.dev => Env(
      flavor: flavor,
      apiBaseUrl: _stagingApi,
      wsUrl: _stagingWs,
      useMockData: true,
      // Mock data: nothing leaves the device.
      pinning: const PinningConfig.disabled(),
      appCheck: const AppCheckConfig(enabled: true),
      rasp: const RaspConfig(
        androidPackageName: 'com.technamah.foresight.dev',
        iosBundleIds: <String>['com.technamah.foresight.dev'],
      ),
      appLockTimeout: _appLockTimeout,
      // The mock store sells Pro in dev.
      revenueCatAndroidKey: '',
    ),
    Flavor.staging => Env(
      flavor: flavor,
      apiBaseUrl: _stagingApi,
      wsUrl: _stagingWs,
      useMockData: false,
      pinning: _stagingPinning,
      appCheck: const AppCheckConfig(enabled: true),
      rasp: const RaspConfig(
        androidPackageName: 'com.technamah.foresight.staging',
        iosBundleIds: <String>['com.technamah.foresight.staging'],
      ),
      appLockTimeout: _appLockTimeout,
      revenueCatAndroidKey: _revenueCatAndroidKey,
    ),
    Flavor.prod => Env(
      flavor: flavor,
      apiBaseUrl: _stagingApi,
      wsUrl: _stagingWs,
      useMockData: false,
      pinning: _stagingPinning,
      appCheck: const AppCheckConfig(enabled: true),
      rasp: const RaspConfig(
        androidPackageName: 'com.technamah.foresight',
        iosBundleIds: <String>['com.technamah.foresight'],
      ),
      appLockTimeout: _appLockTimeout,
      revenueCatAndroidKey: _revenueCatAndroidKey,
    ),
  };

  static const _appLockTimeout = Duration(minutes: 5);

  // Given per flavour build with --dart-define=REVENUECAT_ANDROID_KEY=goog_…
  // (the staging or the prod app's key in RevenueCat); never committed.
  static const _revenueCatAndroidKey = String.fromEnvironment(
    'REVENUECAT_ANDROID_KEY',
  );

  /// The staging backend on Cloud Run (project foresight-tn-bff-staging).
  static const stagingHost = 'foresight-bff-775369890866.us-central1.run.app';
  static final Uri _stagingApi = Uri.https(stagingHost, '/v1');
  static final Uri _stagingWs = Uri.parse('wss://$stagingHost/v1/ws');

  // Not enforced yet. Cloud Run serves a Google-managed certificate whose key
  // Google replaces on its own schedule (this leaf expires on 26 Jan 2027),
  // so a pinned leaf key would cut the app off at the next rotation, and the
  // pinner can only check the leaf.
  // TODO(sprint-7): pin Google Trust Services as the trust anchor instead;
  // project_status.md has the current chain and pins.
  static final PinningConfig _stagingPinning = PinningConfig(
    hosts: const <String>{stagingHost},
    pins: const <String>{},
  );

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

  /// RevenueCat's public SDK key for Android, for the Pro store. Empty in dev,
  /// which has the mock store, and in any build not given one: no store.
  final String revenueCatAndroidKey;
}

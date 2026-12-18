import 'package:foresight/app/bindings/data_layer.dart';
import 'package:foresight/app/startup/push_notifications.dart';
import 'package:foresight/app/startup/session_expiry_listener.dart';
import 'package:foresight/app/startup/session_reminder_service.dart';
import 'package:foresight/core/config/env.dart';
import 'package:foresight/core/config/feature_flags.dart';
import 'package:foresight/core/config/flavor.dart';
import 'package:foresight/core/network/api_client.dart';
import 'package:foresight/core/network/connection_monitor.dart';
import 'package:foresight/core/security/app_check_service.dart';
import 'package:foresight/core/security/app_lock_service.dart';
import 'package:foresight/core/security/biometric_service.dart';
import 'package:foresight/core/security/rasp_service.dart';
import 'package:foresight/core/security/screen_protection_service.dart';
import 'package:foresight/core/security/secure_storage_service.dart';
import 'package:foresight/core/services/analytics_service.dart';
import 'package:foresight/core/services/dialog_service.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/core/services/purchases_service.dart';
import 'package:foresight/core/services/push_service.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:foresight/core/services/theme_service.dart';
import 'package:foresight/core/utils/logger.dart';
import 'package:foresight/data/models/device.dart';
import 'package:foresight/data/realtime/realtime_service.dart';
import 'package:foresight/data/repositories/alerts_repository.dart';
import 'package:foresight/data/repositories/config_repository.dart';
import 'package:foresight/domain/real_money_gate.dart';
import 'package:foresight/modules/app_lock/app_lock_view_model.dart';
import 'package:foresight/modules/offline/offline_banner_view_model.dart';
import 'package:get/get.dart';

import 'fake_app_check_service.dart';
import 'fake_app_lock_service.dart';
import 'fake_biometric_service.dart';
import 'fake_dialog_service.dart';
import 'fake_rasp_service.dart';
import 'fake_realtime_service.dart';
import 'fake_screen_protection_service.dart';
import 'fake_secure_storage_service.dart';
import 'fake_session_manager.dart';
import 'fake_session_reminder_service.dart';
import 'recording_analytics_service.dart';
import 'unused_api_client.dart';

/// Registers the same types as `InitialBinding`, with fakes by default and
/// nothing permanent. Pass it to `ForesightApp(initialBinding: ...)`, or call
/// [dependencies] directly in a unit test. Keep a reference to the fakes you
/// pass in.
///
/// [session] is registered as `SessionService`, and as `SessionManager` too
/// when it is one. A plain `SessionService` fake (the Sprint 0 tests) leaves
/// `SessionManager` to a fresh `FakeSessionManager`.
class TestInitialBinding extends Bindings {
  TestInitialBinding({
    Env? env,
    SessionService? session,
    NavigationService? navigation,
    FeatureFlagService? featureFlags,
    AppLogger? logger,
    SecureStorageService? storage,
    ApiClient? api,
    ConnectionMonitor? connection,
    AppCheckService? appCheck,
    RaspService? rasp,
    ScreenProtectionService? screenProtection,
    BiometricService? biometrics,
    AppLockService? appLock,
    ThemeService? theme,
    DialogService? dialog,
    AnalyticsService? analytics,
    RealtimeService? realtime,
    PushService? push,
    PurchasesService? purchases,
    SessionReminderService? reminders,
  }) : env = env ?? Env.forFlavor(Flavor.dev),
       session = session ?? FakeSessionManager(),
       navigation = navigation ?? const GetNavigationService(),
       featureFlags = featureFlags ?? FeatureFlagService(flavor: Flavor.dev),
       logger = logger ?? const SilentLogger(),
       storage = storage ?? FakeSecureStorageService(),
       api = api ?? const UnusedApiClient(),
       connection = connection ?? ConnectionMonitor(),
       appCheck = appCheck ?? FakeAppCheckService(),
       rasp = rasp ?? FakeRaspService(),
       screenProtection = screenProtection ?? FakeScreenProtectionService(),
       biometrics = biometrics ?? FakeBiometricService(),
       appLock = appLock ?? FakeAppLockService(),
       theme = theme ?? StoredThemeService(storage: FakeSecureStorageService()),
       dialog = dialog ?? FakeDialogService(),
       analytics = analytics ?? RecordingAnalyticsService(),
       realtime = realtime ?? FakeRealtimeService(),
       push = push ?? const UnavailablePushService(),
       purchases = purchases ?? const UnavailablePurchasesService(),
       reminders = reminders ?? FakeSessionReminderService();

  final Env env;
  final SessionService session;
  final NavigationService navigation;
  final FeatureFlagService featureFlags;
  final AppLogger logger;
  final SecureStorageService storage;
  final ApiClient api;
  final ConnectionMonitor connection;
  final AppCheckService appCheck;
  final RaspService rasp;
  final ScreenProtectionService screenProtection;
  final BiometricService biometrics;
  final AppLockService appLock;
  final ThemeService theme;
  final DialogService dialog;
  final AnalyticsService analytics;
  final RealtimeService realtime;
  final PushService push;
  final PurchasesService purchases;
  final SessionReminderService reminders;

  /// [session] when it is a `SessionManager`, otherwise its own fake.
  late final SessionManager sessionManager = switch (session) {
    final SessionManager manager => manager,
    _ => FakeSessionManager(),
  };

  @override
  void dependencies() {
    Get
      ..put<Env>(env)
      ..put<FeatureFlagService>(featureFlags)
      ..put<AppLogger>(logger)
      ..put<SecureStorageService>(storage)
      ..put<SessionManager>(sessionManager)
      ..put<SessionService>(session)
      ..put<ApiClient>(api)
      ..put<ConnectionMonitor>(connection)
      ..put<AppCheckService>(appCheck)
      ..put<RaspService>(rasp)
      ..put<RealMoneyGate>(
        RealMoneyGate(flags: featureFlags, session: session, rasp: rasp),
      )
      ..put<ScreenProtectionService>(screenProtection)
      ..put<BiometricService>(biometrics)
      ..put<AppLockService>(appLock)
      ..put<ThemeService>(theme)
      ..put<AppLockViewModel>(
        AppLockViewModel(
          lock: appLock,
          rasp: rasp,
          updateRequired: featureFlags.updateRequired,
        ),
      )
      ..put<NavigationService>(navigation)
      ..put<DialogService>(dialog)
      ..put<AnalyticsService>(analytics)
      ..put<RealtimeService>(realtime)
      ..put<PushService>(push)
      ..put<PurchasesService>(purchases)
      ..put<SessionReminderService>(reminders)
      ..put<SessionExpiryListener>(
        SessionExpiryListener(session: sessionManager, navigation: navigation)
          ..start(),
      );
    // The real data layer, over [api].
    DataLayer.register(
      demoEngagement: env.useMockData,
      api: api,
      session: sessionManager,
      featureFlags: featureFlags,
      logger: logger,
    );
    Get
      ..put<OfflineBannerViewModel>(
        OfflineBannerViewModel(
          connection: connection,
          config: Get.find<ConfigRepository>(),
        ),
      )
      ..put<DeviceRegistration>(
        DeviceRegistration(
          session: sessionManager,
          push: push,
          alerts: Get.find<AlertsRepository>(),
          platform: DevicePlatform.android,
        ),
      )
      ..put<PushOpener>(
        PushOpener(
          push: push,
          session: sessionManager,
          navigation: navigation,
          dialog: dialog,
        ),
      );
  }
}

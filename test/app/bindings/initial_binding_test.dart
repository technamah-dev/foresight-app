import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/app.dart';
import 'package:foresight/app/bindings/initial_binding.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/app/startup/push_notifications.dart';
import 'package:foresight/app/startup/session_expiry_listener.dart';
import 'package:foresight/app/startup/session_reminder_service.dart';
import 'package:foresight/core/config/env.dart';
import 'package:foresight/core/config/feature_flags.dart';
import 'package:foresight/core/config/flavor.dart';
import 'package:foresight/core/network/api_client.dart';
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
import 'package:foresight/core/utils/logger.dart';
import 'package:foresight/data/realtime/realtime_service.dart';
import 'package:foresight/data/repositories/account_repository.dart';
import 'package:foresight/data/repositories/ai_brief_repository.dart';
import 'package:foresight/data/repositories/alerts_repository.dart';
import 'package:foresight/data/repositories/auth_repository.dart';
import 'package:foresight/data/repositories/config_repository.dart';
import 'package:foresight/data/repositories/eligibility_repository.dart';
import 'package:foresight/data/repositories/impl/account_repository_impl.dart';
import 'package:foresight/data/repositories/impl/auth_repository_impl.dart';
import 'package:foresight/data/repositories/impl/config_repository_impl.dart';
import 'package:foresight/data/repositories/impl/eligibility_repository_impl.dart';
import 'package:foresight/data/repositories/impl/engagement_repositories.dart';
import 'package:foresight/data/repositories/impl/market_repository_impl.dart';
import 'package:foresight/data/repositories/impl/practice_trading_repository.dart';
import 'package:foresight/data/repositories/limits_repository.dart';
import 'package:foresight/data/repositories/market_repository.dart';
import 'package:foresight/data/repositories/referrals_repository.dart';
import 'package:foresight/data/repositories/trading_repository.dart';
import 'package:foresight/domain/onboarding_flow.dart';
import 'package:foresight/domain/real_money_gate.dart';
import 'package:foresight/modules/app_lock/app_lock_view_model.dart';
import 'package:get/get.dart';

import '../../helpers/fake_app_startup.dart';
import '../../helpers/fake_servers.dart';
import '../../helpers/fake_session_manager.dart';
import '../../helpers/recording_api_client.dart';

void main() {
  tearDown(Get.reset);

  group('InitialBinding', () {
    test('registers every app-wide service under its interface type', () {
      final env = Env.forFlavor(Flavor.staging);
      final services = fakeAppServices();

      InitialBinding(env, services).dependencies();

      expect(Get.find<Env>(), same(env));
      expect(
        Get.find<FeatureFlagService>().isEnabled(Feature.realMoneyTrading),
        isFalse,
      );
      expect(Get.find<AppLogger>(), same(services.logger));
      expect(Get.find<SecureStorageService>(), same(services.storage));
      expect(Get.find<SessionManager>(), same(services.session));
      expect(Get.find<ApiClient>(), same(services.api));
      expect(Get.find<AppCheckService>(), same(services.appCheck));
      expect(Get.find<RaspService>(), same(services.rasp));
      expect(Get.find<RealMoneyGate>().isOpen, isFalse);
      expect(
        Get.find<ScreenProtectionService>(),
        same(services.screenProtection),
      );
      expect(Get.find<BiometricService>(), same(services.biometrics));
      expect(Get.find<AppLockService>(), same(services.appLock));
      expect(
        Get.find<AppLockViewModel>().isLocked,
        same(services.appLock.isLocked),
      );
      expect(Get.find<NavigationService>(), isA<GetNavigationService>());
      expect(Get.isRegistered<SessionExpiryListener>(), isTrue);
      expect(Get.find<DialogService>(), isA<GetDialogService>());
      expect(Get.find<AnalyticsService>(), isA<DebugAnalyticsService>());
      expect(Get.find<AuthRepository>(), isA<AuthRepositoryImpl>());
      expect(Get.find<AccountRepository>(), isA<AccountRepositoryImpl>());
      expect(
        Get.find<EligibilityRepository>(),
        isA<EligibilityRepositoryImpl>(),
      );
      expect(Get.find<ConfigRepository>(), isA<ConfigRepositoryImpl>());
      expect(Get.find<MarketRepository>(), isA<MarketRepositoryImpl>());
      expect(Get.find<TradingRepository>(), isA<PracticeTradingRepository>());
      expect(Get.find<AlertsRepository>(), isA<AlertsRepositoryImpl>());
      expect(Get.find<AiBriefRepository>(), isA<AiBriefRepositoryImpl>());
      expect(Get.find<ReferralsRepository>(), isA<ReferralsRepositoryImpl>());
      expect(Get.find<LimitsRepository>(), isA<LimitsRepositoryImpl>());
      expect(
        Get.find<SessionReminderService>(),
        isA<TimedSessionReminderService>(),
      );
      expect(Get.find<PushService>(), same(services.push));
      expect(Get.find<PurchasesService>(), same(services.purchases));
      expect(Get.isRegistered<DeviceRegistration>(), isTrue);
      expect(Get.isRegistered<PushOpener>(), isTrue);
      expect(Get.find<RealtimeService>(), same(services.realtime));
      expect(Get.isRegistered<OnboardingFlow>(), isTrue);
    });

    test('the guards and the repositories share one session', () {
      final services = fakeAppServices();

      InitialBinding(Env.forFlavor(Flavor.prod), services).dependencies();

      expect(Get.find<SessionService>(), same(Get.find<SessionManager>()));
    });

    test('registers them as permanent', () async {
      InitialBinding(
        Env.forFlavor(Flavor.dev),
        fakeAppServices(),
      ).dependencies();

      await Get.deleteAll();

      final registered = <String, bool Function()>{
        'Env': () => Get.isRegistered<Env>(),
        'FeatureFlagService': () => Get.isRegistered<FeatureFlagService>(),
        'AppLogger': () => Get.isRegistered<AppLogger>(),
        'SecureStorageService': () => Get.isRegistered<SecureStorageService>(),
        'SessionManager': () => Get.isRegistered<SessionManager>(),
        'SessionService': () => Get.isRegistered<SessionService>(),
        'ApiClient': () => Get.isRegistered<ApiClient>(),
        'AppCheckService': () => Get.isRegistered<AppCheckService>(),
        'RaspService': () => Get.isRegistered<RaspService>(),
        'RealMoneyGate': () => Get.isRegistered<RealMoneyGate>(),
        'ScreenProtectionService': () =>
            Get.isRegistered<ScreenProtectionService>(),
        'BiometricService': () => Get.isRegistered<BiometricService>(),
        'AppLockService': () => Get.isRegistered<AppLockService>(),
        'AppLockViewModel': () => Get.isRegistered<AppLockViewModel>(),
        'NavigationService': () => Get.isRegistered<NavigationService>(),
        'SessionExpiryListener': () =>
            Get.isRegistered<SessionExpiryListener>(),
        'DialogService': () => Get.isRegistered<DialogService>(),
        'AnalyticsService': () => Get.isRegistered<AnalyticsService>(),
        'AuthRepository': () => Get.isRegistered<AuthRepository>(),
        'AccountRepository': () => Get.isRegistered<AccountRepository>(),
        'EligibilityRepository': () =>
            Get.isRegistered<EligibilityRepository>(),
        'ConfigRepository': () => Get.isRegistered<ConfigRepository>(),
        'MarketRepository': () => Get.isRegistered<MarketRepository>(),
        'RealtimeService': () => Get.isRegistered<RealtimeService>(),
        'OnboardingFlow': () => Get.isRegistered<OnboardingFlow>(),
      };
      for (final MapEntry(key: type, value: isRegistered)
          in registered.entries) {
        expect(isRegistered(), isTrue, reason: type);
      }
    });

    testWidgets('an expired session sends the user to Welcome', (tester) async {
      final session = FakeSessionManager(
        isAuthenticated: true,
        hasAcceptedCurrentDisclosures: true,
      );
      addTearDown(session.close);
      await tester.pumpWidget(
        ForesightApp(
          initialBinding: InitialBinding(
            Env.forFlavor(Flavor.dev),
            fakeAppServices(
              session: session,
              api: RecordingApiClient(onboardedServer),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(Get.currentRoute, Routes.home);

      // The real session wipes itself before it reports the expiry.
      session
        ..isAuthenticated = false
        ..emit(SessionEvent.expired);
      await tester.pumpAndSettle();

      expect(Get.currentRoute, Routes.welcome);
      expect(Get.key.currentState!.canPop(), isFalse);
    });
  });
}

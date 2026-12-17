import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/app.dart';
import 'package:foresight/app/bindings/initial_binding.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/app/startup/session_expiry_listener.dart';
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
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:foresight/core/utils/logger.dart';
import 'package:foresight/modules/app_lock/app_lock_view_model.dart';
import 'package:get/get.dart';

import '../../helpers/fake_app_startup.dart';
import '../../helpers/fake_session_manager.dart';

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
        'ScreenProtectionService': () =>
            Get.isRegistered<ScreenProtectionService>(),
        'BiometricService': () => Get.isRegistered<BiometricService>(),
        'AppLockService': () => Get.isRegistered<AppLockService>(),
        'AppLockViewModel': () => Get.isRegistered<AppLockViewModel>(),
        'NavigationService': () => Get.isRegistered<NavigationService>(),
        'SessionExpiryListener': () =>
            Get.isRegistered<SessionExpiryListener>(),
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
            fakeAppServices(session: session),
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

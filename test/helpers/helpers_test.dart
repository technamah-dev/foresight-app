import 'package:flutter_test/flutter_test.dart';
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
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/core/services/purchases_service.dart';
import 'package:foresight/core/services/push_service.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:foresight/core/utils/logger.dart';
import 'package:foresight/data/models/market_tick.dart';
import 'package:foresight/data/realtime/realtime_service.dart';
import 'package:foresight/modules/app_lock/app_lock_view_model.dart';
import 'package:get/get.dart';

import 'fake_app_check_service.dart';
import 'fake_app_lock_service.dart';
import 'fake_app_startup.dart';
import 'fake_biometric_service.dart';
import 'fake_navigation_service.dart';
import 'fake_rasp_service.dart';
import 'fake_realtime_service.dart';
import 'fake_screen_protection_service.dart';
import 'fake_secure_storage_service.dart';
import 'fake_session_manager.dart';
import 'fake_session_reminder_service.dart';
import 'fake_session_service.dart';
import 'test_initial_binding.dart';
import 'unused_api_client.dart';

void main() {
  tearDown(Get.reset);

  group('FakeSessionService', () {
    test('starts signed out and can be changed mid-test', () {
      final session = FakeSessionService();
      expect(session.isAuthenticated, isFalse);
      expect(session.hasAcceptedCurrentDisclosures, isFalse);
      expect(session.isRealMoneyEligible, isFalse);
      expect(session.isPro, isFalse);

      session
        ..isAuthenticated = true
        ..isPro = true;
      expect(session.isAuthenticated, isTrue);
      expect(session.isPro, isTrue);
    });
  });

  group('FakeNavigationService', () {
    test('records every call in order', () async {
      final navigation = FakeNavigationService()..result = 'done';

      final result = await navigation.toNamed('/a', arguments: 1);
      await navigation.offAllNamed('/b');
      navigation.back();

      expect(result, 'done');
      expect(navigation.calls, <NavigationCall>[
        (method: 'toNamed', route: '/a', arguments: 1),
        (method: 'offAllNamed', route: '/b', arguments: null),
        (method: 'back', route: null, arguments: null),
      ]);
    });
  });

  group('TestInitialBinding', () {
    test('registers the given fakes under the InitialBinding types', () {
      final session = FakeSessionService(isAuthenticated: true);
      final navigation = FakeNavigationService();

      TestInitialBinding(
        session: session,
        navigation: navigation,
      ).dependencies();

      expect(Get.find<SessionService>(), same(session));
      expect(Get.find<NavigationService>(), same(navigation));
      expect(Get.find<Env>().flavor, Flavor.dev);
      expect(
        Get.find<FeatureFlagService>().isEnabled(Feature.realMoneyTrading),
        isFalse,
      );
    });

    test('registers a fake for every InitialBinding type by default', () {
      TestInitialBinding().dependencies();

      expect(Get.find<SessionManager>(), isA<FakeSessionManager>());
      expect(Get.find<SessionService>(), same(Get.find<SessionManager>()));
      expect(Get.find<AppLogger>(), isA<SilentLogger>());
      expect(Get.find<SecureStorageService>(), isA<FakeSecureStorageService>());
      expect(Get.find<ApiClient>(), isA<UnusedApiClient>());
      expect(Get.find<AppCheckService>(), isA<FakeAppCheckService>());
      expect(Get.find<RaspService>(), isA<FakeRaspService>());
      expect(
        Get.find<ScreenProtectionService>(),
        isA<FakeScreenProtectionService>(),
      );
      expect(Get.find<BiometricService>(), isA<FakeBiometricService>());
      expect(Get.find<AppLockService>(), isA<FakeAppLockService>());
      expect(
        Get.find<AppLockViewModel>().isLocked,
        same(Get.find<AppLockService>().isLocked),
      );
      expect(Get.isRegistered<SessionExpiryListener>(), isTrue);
      expect(Get.find<RealtimeService>(), isA<FakeRealtimeService>());
      expect(Get.find<PushService>(), isA<UnavailablePushService>());
      expect(Get.find<PurchasesService>(), isA<UnavailablePurchasesService>());
      expect(
        Get.find<SessionReminderService>(),
        isA<FakeSessionReminderService>(),
      );
      expect(Get.isRegistered<DeviceRegistration>(), isTrue);
      expect(Get.isRegistered<PushOpener>(), isTrue);
    });

    test('a plain SessionService fake leaves SessionManager to its own '
        'fake', () {
      final session = FakeSessionService();
      final binding = TestInitialBinding(session: session)..dependencies();

      expect(Get.find<SessionService>(), same(session));
      expect(Get.find<SessionManager>(), same(binding.sessionManager));
      expect(binding.sessionManager, isNot(same(session)));
    });

    test('the expiry listener follows the registered session', () async {
      final session = FakeSessionManager();
      final navigation = FakeNavigationService();
      addTearDown(session.close);
      TestInitialBinding(
        session: session,
        navigation: navigation,
      ).dependencies();

      session.emit(SessionEvent.expired);
      await pumpEventQueue();

      expect(navigation.calls.single.route, '/welcome');
    });

    test('registrations are not permanent', () async {
      TestInitialBinding().dependencies();

      await Get.deleteAll();

      expect(Get.isRegistered<SessionService>(), isFalse);
      expect(Get.isRegistered<SessionManager>(), isFalse);
      expect(Get.isRegistered<AppLockViewModel>(), isFalse);
      expect(Get.isRegistered<SessionExpiryListener>(), isFalse);
    });
  });

  group('UnusedApiClient', () {
    test('every call fails, naming the request', () async {
      const api = UnusedApiClient();
      final calls = <String, Future<Object?> Function()>{
        'GET /a': () => api.get('/a'),
        'POST /b': () => api.post('/b'),
        'PUT /c': () => api.put('/c'),
        'PATCH /d': () => api.patch('/d'),
        'DELETE /e': () => api.delete('/e'),
      };

      for (final MapEntry(key: request, value: call) in calls.entries) {
        await expectLater(
          call(),
          throwsA(
            isA<StateError>().having(
              (error) => error.message,
              'message',
              'unexpected API call: $request',
            ),
          ),
        );
      }
    });
  });

  group('FakeRealtimeService', () {
    test('sends ticks to listeners of the ticker and reports status', () async {
      final realtime = FakeRealtimeService();
      final ticks = <MarketTick>[];
      final statuses = <RealtimeStatus>[];
      realtime.statusChanges.listen(statuses.add);
      final subscription = realtime.ticker('A').listen(ticks.add);

      realtime
        ..ticker('B')
        ..emit(const MarketTick(ticker: 'A'))
        ..emit(const MarketTick(ticker: 'B'))
        ..emit(const MarketTick(ticker: 'C'))
        ..setStatus(RealtimeStatus.live);
      await pumpEventQueue();

      expect(ticks.single.ticker, 'A');
      expect(realtime.listening, <String>{'A'});
      expect(realtime.status, RealtimeStatus.live);
      expect(statuses, <RealtimeStatus>[RealtimeStatus.live]);
      await subscription.cancel();
      expect(realtime.listening, isEmpty);
    });
  });

  group('FakeAppStartup', () {
    test('returns its services and records each env', () async {
      final startup = FakeAppStartup();
      final env = Env.forFlavor(Flavor.prod);

      expect(await startup.start(env), same(startup.services));
      expect(startup.envs, <Env>[env]);
    });

    test('fakeAppServices uses the fakes it is given', () {
      final session = FakeSessionManager();

      expect(fakeAppServices(session: session).session, same(session));
      expect(fakeAppServices().api, isA<UnusedApiClient>());
      expect(fakeAppServices().realtime, isA<FakeRealtimeService>());
    });
  });
}

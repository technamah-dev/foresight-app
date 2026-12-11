import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/config/env.dart';
import 'package:foresight/core/config/feature_flags.dart';
import 'package:foresight/core/config/flavor.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:get/get.dart';

import 'fake_navigation_service.dart';
import 'fake_session_service.dart';
import 'test_initial_binding.dart';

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

    test('registrations are not permanent', () async {
      TestInitialBinding().dependencies();

      await Get.deleteAll();

      expect(Get.isRegistered<SessionService>(), isFalse);
    });
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/bindings/initial_binding.dart';
import 'package:foresight/core/config/env.dart';
import 'package:foresight/core/config/feature_flags.dart';
import 'package:foresight/core/config/flavor.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:get/get.dart';

void main() {
  tearDown(Get.reset);

  group('InitialBinding', () {
    test('registers the app-wide services under their interface types', () {
      final env = Env.forFlavor(Flavor.staging);

      InitialBinding(env).dependencies();

      expect(Get.find<Env>(), same(env));
      expect(Get.find<SessionService>(), isA<SignedOutSessionService>());
      expect(Get.find<NavigationService>(), isA<GetNavigationService>());
      expect(
        Get.find<FeatureFlagService>().isEnabled(Feature.realMoneyTrading),
        isFalse,
      );
    });

    test('registers them as permanent', () async {
      InitialBinding(Env.forFlavor(Flavor.dev)).dependencies();

      await Get.deleteAll();

      expect(Get.isRegistered<Env>(), isTrue);
      expect(Get.isRegistered<FeatureFlagService>(), isTrue);
      expect(Get.isRegistered<SessionService>(), isTrue);
      expect(Get.isRegistered<NavigationService>(), isTrue);
    });
  });
}

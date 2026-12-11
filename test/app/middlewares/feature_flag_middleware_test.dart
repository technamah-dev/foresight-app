import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/middlewares/feature_flag_middleware.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/core/config/feature_flags.dart';
import 'package:foresight/core/config/flavor.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

class _MockFeatureFlagService extends Mock implements FeatureFlagService;

// The only way to switch real-money trading on: a build that allows it AND
// the remote flag.
FeatureFlagService _flags({required bool realMoneyTrading}) =>
    FeatureFlagService(flavor: Flavor.dev, realMoneyAllowedByBuild: true)
      ..remote = FeatureFlags(realMoneyTrading: realMoneyTrading);

void main() {
  const route = '/a-phase-2-route';

  tearDown(Get.reset);

  group('FeatureFlagMiddleware (constructor injection)', () {
    test('lets the user through when the flag is on', () {
      final middleware = FeatureFlagMiddleware(
        Feature.realMoneyTrading,
        flags: _flags(realMoneyTrading: true),
      );

      expect(middleware.redirect(route), isNull);
    });

    test('redirects to Routes.notFound when the flag is off', () {
      final middleware = FeatureFlagMiddleware(
        Feature.realMoneyTrading,
        flags: _flags(realMoneyTrading: false),
      );

      final settings = middleware.redirect(route);

      expect(settings?.name, Routes.notFound);
      expect(settings?.arguments, isNull);
    });

    test('every feature is hidden by default', () {
      final flags = FeatureFlagService(flavor: Flavor.prod);

      for (final feature in Feature.values) {
        expect(
          FeatureFlagMiddleware(feature, flags: flags).redirect(route)?.name,
          Routes.notFound,
          reason: '$feature',
        );
      }
    });

    test('asks for its own feature, on every call', () {
      final flags = _MockFeatureFlagService();
      when(() => flags.isEnabled(Feature.realMoneyTrading)).thenReturn(false);
      final middleware = FeatureFlagMiddleware(
        Feature.realMoneyTrading,
        flags: flags,
      );

      expect(middleware.feature, Feature.realMoneyTrading);
      expect(middleware.redirect(route)?.name, Routes.notFound);
      when(() => flags.isEnabled(Feature.realMoneyTrading)).thenReturn(true);
      expect(middleware.redirect(route), isNull);

      verify(() => flags.isEnabled(Feature.realMoneyTrading)).called(2);
      verifyNoMoreInteractions(flags);
    });

    test('runs first, at priority 10, unless told otherwise', () {
      final flags = FeatureFlagService(flavor: Flavor.dev);

      expect(
        FeatureFlagMiddleware(Feature.realMoneyTrading, flags: flags).priority,
        10,
      );
      expect(
        FeatureFlagMiddleware(
          Feature.realMoneyTrading,
          flags: flags,
          priority: 1,
        ).priority,
        1,
      );
    });
  });

  group('FeatureFlagMiddleware (Get.find fallback)', () {
    test('resolves FeatureFlagService lazily, at redirect time', () {
      // Built before anything is registered, like the page table.
      final middleware = FeatureFlagMiddleware(Feature.realMoneyTrading);
      final flags = _flags(realMoneyTrading: false);
      Get.put<FeatureFlagService>(flags);

      expect(middleware.redirect(route)?.name, Routes.notFound);

      flags.remote = const FeatureFlags(realMoneyTrading: true);
      expect(middleware.redirect(route), isNull);
    });

    test('prefers the injected service over the registered one', () {
      Get.put<FeatureFlagService>(_flags(realMoneyTrading: false));
      final middleware = FeatureFlagMiddleware(
        Feature.realMoneyTrading,
        flags: _flags(realMoneyTrading: true),
      );

      expect(middleware.redirect(route), isNull);
    });
  });
}

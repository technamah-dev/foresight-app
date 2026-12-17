import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/config/feature_flags.dart';
import 'package:foresight/core/config/flavor.dart';

void main() {
  group('FeatureFlags', () {
    test('everything defaults to off', () {
      expect(const FeatureFlags().realMoneyTrading, isFalse);
    });
  });

  group('RealMoneyGuard', () {
    test('ships with prod locked and no build opt-in', () {
      expect(RealMoneyGuard.prodUnlocked, isFalse);
      expect(RealMoneyGuard.compiledIn, isFalse);
    });

    test('allows nothing by default', () {
      for (final flavor in Flavor.values) {
        expect(RealMoneyGuard.allows(flavor), isFalse, reason: flavor.name);
      }
    });

    // flavour, compiledIn, prodUnlocked → allowed
    const truthTable = <(Flavor, bool, bool, bool)>[
      (Flavor.dev, false, false, false),
      (Flavor.dev, false, true, false),
      (Flavor.dev, true, false, true),
      (Flavor.dev, true, true, true),
      (Flavor.staging, false, false, false),
      (Flavor.staging, false, true, false),
      (Flavor.staging, true, false, true),
      (Flavor.staging, true, true, true),
      (Flavor.prod, false, false, false),
      (Flavor.prod, false, true, false),
      (Flavor.prod, true, false, false),
      (Flavor.prod, true, true, true),
    ];

    for (final (flavor, compiledIn, prodUnlocked, allowed) in truthTable) {
      test('${flavor.name}, compiledIn: $compiledIn, '
          'prodUnlocked: $prodUnlocked → $allowed', () {
        expect(
          RealMoneyGuard.allows(
            flavor,
            compiledIn: compiledIn,
            prodUnlocked: prodUnlocked,
          ),
          allowed,
        );
      });
    }
  });

  group('FeatureFlagService', () {
    const remoteOn = FeatureFlags(realMoneyTrading: true);

    test('starts with every remote flag off', () {
      final service = FeatureFlagService(flavor: Flavor.dev);
      expect(service.remote.realMoneyTrading, isFalse);
    });

    test('every feature is off by default in every flavour', () {
      for (final flavor in Flavor.values) {
        final service = FeatureFlagService(flavor: flavor);
        for (final feature in Feature.values) {
          expect(service.isEnabled(feature), isFalse, reason: flavor.name);
        }
      }
    });

    test('market sort follows the server flag alone', () {
      final service = FeatureFlagService(
        flavor: Flavor.prod,
        realMoneyAllowedByBuild: false,
      );
      expect(service.isEnabled(Feature.marketSort), isFalse);

      service.remote = const FeatureFlags(marketSort: true);

      expect(service.isEnabled(Feature.marketSort), isTrue);
      expect(service.isEnabled(Feature.realMoneyTrading), isFalse);
    });

    test('the remote flag alone never enables real-money trading', () {
      for (final flavor in Flavor.values) {
        final service = FeatureFlagService(flavor: flavor)..remote = remoteOn;
        expect(
          service.isEnabled(Feature.realMoneyTrading),
          isFalse,
          reason: flavor.name,
        );
      }
    });

    test('the build opt-in alone never enables real-money trading', () {
      final service = FeatureFlagService(
        flavor: Flavor.dev,
        realMoneyAllowedByBuild: true,
      );
      expect(service.isEnabled(Feature.realMoneyTrading), isFalse);
    });

    test(
      'dev turns on only with both the build opt-in and the remote flag',
      () {
        final service = FeatureFlagService(
          flavor: Flavor.dev,
          realMoneyAllowedByBuild: RealMoneyGuard.allows(
            Flavor.dev,
            compiledIn: true,
          ),
        )..remote = remoteOn;
        expect(service.isEnabled(Feature.realMoneyTrading), isTrue);
      },
    );

    test('prod stays off with the remote flag on and the build opt-in '
        'while prod is locked', () {
      final service = FeatureFlagService(
        flavor: Flavor.prod,
        realMoneyAllowedByBuild: RealMoneyGuard.allows(
          Flavor.prod,
          compiledIn: true,
        ),
      )..remote = remoteOn;
      expect(service.isEnabled(Feature.realMoneyTrading), isFalse);
    });

    test('switching the remote flag off again disables the feature', () {
      final service = FeatureFlagService(
        flavor: Flavor.dev,
        realMoneyAllowedByBuild: true,
      )..remote = remoteOn;
      expect(service.isEnabled(Feature.realMoneyTrading), isTrue);

      service.remote = const FeatureFlags();
      expect(service.isEnabled(Feature.realMoneyTrading), isFalse);
    });
  });
}

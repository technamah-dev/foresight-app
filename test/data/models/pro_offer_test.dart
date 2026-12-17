import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/data/models/pro_offer.dart';

const _monthly = ProPackage(
  id: r'$rc_monthly',
  productId: 'pro_monthly',
  plan: ProPlan.monthly,
  priceText: '[TODO: price]',
);
const _yearly = ProPackage(
  id: r'$rc_annual',
  productId: 'pro_yearly',
  plan: ProPlan.yearly,
  priceText: '[TODO: price]',
);
const _unlisted = ProPackage(
  id: 'other',
  productId: 'pro_monthly_old',
  plan: ProPlan.monthly,
  priceText: '[TODO: price]',
);

void main() {
  group('ProOffer', () {
    test('offers the packages whose product the server lists', () {
      final offer = ProOffer.listed(
        <ProPackage>[_unlisted, _yearly, _monthly],
        <String>['pro_monthly', 'pro_yearly'],
      );

      expect(offer.monthly, same(_monthly));
      expect(offer.yearly, same(_yearly));
      expect(offer.packages, <ProPackage>[_monthly, _yearly]);
      expect(offer.isEmpty, isFalse);
    });

    test('the first listed package of a plan wins', () {
      const second = ProPackage(
        id: 'second',
        productId: 'pro_monthly',
        plan: ProPlan.monthly,
        priceText: '[TODO: price]',
      );

      final offer = ProOffer.listed(
        <ProPackage>[_monthly, second],
        <String>['pro_monthly'],
      );

      expect(offer.monthly, same(_monthly));
      expect(offer.yearly, isNull);
      expect(offer.packages, <ProPackage>[_monthly]);
    });

    test('nothing listed, nothing offered', () {
      final offer = ProOffer.listed(<ProPackage>[
        _monthly,
        _yearly,
      ], const <String>[]);

      expect(offer.isEmpty, isTrue);
      expect(offer.packages, isEmpty);
      expect(ProOffer.none.isEmpty, isTrue);
    });
  });
}

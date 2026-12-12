import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/services/purchases_service.dart';
import 'package:foresight/data/datasources/mock/mock_account_state.dart';
import 'package:foresight/data/datasources/mock/mock_purchases_service.dart';
import 'package:foresight/data/datasources/mock/mock_routes.dart';

Map<String, Object?> _json(String fixture) =>
    jsonDecode(File('assets/mocks/$fixture').readAsStringSync())
        as Map<String, Object?>;

void main() {
  test('the offer is the mock /config products, with no real price', () {
    final config = _json('config/config.json');

    expect(
      MockPurchasesService.offer.map((package) => package.productId),
      config['proProductIds'],
    );
    expect(
      MockPurchasesService.offer.map((package) => package.plan),
      ProPlan.values,
    );
    for (final package in MockPurchasesService.offer) {
      expect(package.priceText, '[TODO: price]');
    }
  });

  test('a purchase turns Pro on in /me; a restore changes nothing', () async {
    final account = MockAccountState();
    final purchases = MockPurchasesService(account);
    final me = _json('account/me.json');

    await purchases.identify('usr_sample_1');
    expect(await purchases.packages(), MockPurchasesService.offer);
    expect(await purchases.restore(), PurchaseOutcome.completed);
    expect(account.apply(me), same(me));

    final bought = await purchases.buy(MockPurchasesService.offer.first);

    expect(bought, PurchaseOutcome.completed);
    expect(account.apply(me), <String, Object?>{...me, 'isPro': true});
    expect(me['isPro'], isFalse);
    expect(account.apply(null), isNull);
  });

  test('only the /me answers carry the run state', () {
    final account = MockAccountState()..isPro = true;
    final routes = MockRoutes.build(account: account);

    final carrying = <String>[
      for (final route in routes)
        if (route.transform != null && route.pattern.hasMatch('/me'))
          route.method,
    ];

    expect(carrying, <String>['GET', 'PATCH']);
    expect(
      MockRoutes.all.where(
        (route) => route.pattern.hasMatch('/me') && route.transform != null,
      ),
      isEmpty,
    );
    expect(routes, hasLength(MockRoutes.all.length));
  });
}

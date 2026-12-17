import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/services/purchases_service.dart';

void main() {
  test('the plans keep their analytics names', () {
    expect(ProPlan.values.map((plan) => plan.wire), <String>[
      'monthly',
      'yearly',
    ]);
  });

  test('without a store: nothing on offer, nothing bought', () async {
    const purchases = UnavailablePurchasesService();
    const package = ProPackage(
      id: 'monthly',
      productId: 'sample_pro_monthly',
      plan: ProPlan.monthly,
      priceText: 'Store price A',
    );

    await purchases.identify('usr_sample_1');

    expect(await purchases.packages(), isEmpty);
    expect(await purchases.buy(package), PurchaseOutcome.failed);
    expect(await purchases.restore(), PurchaseOutcome.failed);
  });
}

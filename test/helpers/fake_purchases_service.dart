import 'dart:async';

import 'package:foresight/core/services/purchases_service.dart';

/// Packages for the sample `/config` products, with neutral price text.
const List<ProPackage> samplePackages = <ProPackage>[
  ProPackage(
    id: 'monthly',
    productId: 'sample_pro_monthly',
    plan: ProPlan.monthly,
    priceText: 'Store price A',
  ),
  ProPackage(
    id: 'yearly',
    productId: 'sample_pro_yearly',
    plan: ProPlan.yearly,
    priceText: 'Store price B',
  ),
];

/// A [PurchasesService] whose offer and outcomes the test sets.
class FakePurchasesService implements PurchasesService {
  FakePurchasesService({
    this.offer = samplePackages,
    this.buyOutcome = PurchaseOutcome.completed,
    this.restoreOutcome = PurchaseOutcome.completed,
  });

  List<ProPackage> offer;
  PurchaseOutcome buyOutcome;
  PurchaseOutcome restoreOutcome;
  final List<String> calls = <String>[];

  /// When set, purchases wait for it.
  Completer<void>? hold;

  @override
  Future<void> identify(String accountId) async =>
      calls.add('identify $accountId');

  @override
  Future<List<ProPackage>> packages() async {
    calls.add('packages');
    return offer;
  }

  @override
  Future<PurchaseOutcome> buy(ProPackage package) async {
    calls.add('buy ${package.id}');
    await hold?.future;
    return buyOutcome;
  }

  @override
  Future<PurchaseOutcome> restore() async {
    calls.add('restore');
    return restoreOutcome;
  }
}

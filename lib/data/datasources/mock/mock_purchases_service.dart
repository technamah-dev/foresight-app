import 'package:foresight/core/services/purchases_service.dart';
import 'package:foresight/data/datasources/mock/mock_account_state.dart';

/// The dev flavour's store (Sprint 5 spec S5-2): the packages of the mock
/// `/config` products, priced `[TODO: price]` until the real prices are set,
/// and purchases that turn Pro on in the mock API's `/me`. No store is
/// called and nothing is charged.
final class MockPurchasesService implements PurchasesService {
  MockPurchasesService(this._account);

  final MockAccountState _account;

  static const List<ProPackage> offer = <ProPackage>[
    ProPackage(
      id: 'monthly',
      productId: 'sample_pro_monthly',
      plan: ProPlan.monthly,
      priceText: '[TODO: price]',
    ),
    ProPackage(
      id: 'yearly',
      productId: 'sample_pro_yearly',
      plan: ProPlan.yearly,
      priceText: '[TODO: price]',
    ),
  ];

  @override
  Future<void> identify(String accountId) async {}

  @override
  Future<List<ProPackage>> packages() async => offer;

  @override
  Future<PurchaseOutcome> buy(ProPackage package) async {
    _account.isPro = true;
    return PurchaseOutcome.completed;
  }

  /// Restores only what this run bought, so Pro stays as it is.
  @override
  Future<PurchaseOutcome> restore() async => PurchaseOutcome.completed;
}

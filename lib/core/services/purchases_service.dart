/// The Pro subscription plans.
enum ProPlan {
  monthly('monthly'),
  yearly('yearly');

  ProPlan(this.wire);

  /// The name analytics records.
  final String wire;
}

/// One Pro package the store offers. Its price text comes from the store, in
/// the user's currency; the app never works out a price.
final class ProPackage {
  const ProPackage({
    required this.id,
    required this.productId,
    required this.plan,
    required this.priceText,
  });

  /// The store's identifier for the package.
  final String id;

  /// The store product, matched against `/config`'s `proProductIds`.
  /// RevenueCat names a Play subscription `<product id>:<base plan id>`, so
  /// `/config` lists it that way.
  final String productId;
  final ProPlan plan;
  final String priceText;
}

/// How a purchase or a restore ended.
enum PurchaseOutcome {
  /// The store took it. Whether Pro is on is still the server's answer.
  completed,

  /// The user backed out; nothing changes.
  cancelled,

  /// The store could not finish it.
  failed,
}

/// The Pro subscription store (Sprint 5 spec §1 and §3). It only takes
/// purchases: Pro itself is what the server's `/me` says.
abstract interface class PurchasesService {
  /// Ties purchases to the account's opaque id (never an email or a phone
  /// number); call it before [buy] and [restore].
  Future<void> identify(String accountId);

  /// The packages on offer; empty without a store.
  Future<List<ProPackage>> packages();

  /// Never throws: a store error is [PurchaseOutcome.failed].
  Future<PurchaseOutcome> buy(ProPackage package);

  /// Never throws: a store error is [PurchaseOutcome.failed].
  Future<PurchaseOutcome> restore();
}

/// The store in a build without RevenueCat's key: nothing is on offer, so
/// the paywall says Pro isn't available yet.
final class UnavailablePurchasesService implements PurchasesService {
  const UnavailablePurchasesService();

  @override
  Future<void> identify(String accountId) async {}

  @override
  Future<List<ProPackage>> packages() async => const <ProPackage>[];

  @override
  Future<PurchaseOutcome> buy(ProPackage package) async =>
      PurchaseOutcome.failed;

  @override
  Future<PurchaseOutcome> restore() async => PurchaseOutcome.failed;
}

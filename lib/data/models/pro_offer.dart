/// The Pro subscription as the store offers it (Sprint 5 spec §3). Prices are
/// the store's own text: the app never writes or computes one.
library;

enum ProPlan { monthly, yearly }

/// One way to subscribe, as RevenueCat's offering lists it.
final class ProPackage {
  const ProPackage({
    required this.id,
    required this.productId,
    required this.plan,
    required this.priceText,
  });

  /// RevenueCat's package id.
  final String id;

  /// The store product, which `/config` must list.
  final String productId;
  final ProPlan plan;

  /// The price as the user's store shows it, with its currency.
  final String priceText;
}

/// What the paywall offers: at most one package per plan.
final class ProOffer {
  const ProOffer({this.monthly, this.yearly});

  /// The first package of each plan whose product [productIds] lists; the
  /// server decides which products the app may sell.
  factory ProOffer.listed(
    Iterable<ProPackage> packages,
    List<String> productIds,
  ) {
    ProPackage? first(ProPlan plan) {
      for (final package in packages) {
        if (package.plan == plan && productIds.contains(package.productId)) {
          return package;
        }
      }
      return null;
    }

    return ProOffer(
      monthly: first(ProPlan.monthly),
      yearly: first(ProPlan.yearly),
    );
  }

  static const ProOffer none = ProOffer();

  final ProPackage? monthly;
  final ProPackage? yearly;

  bool get isEmpty => monthly == null && yearly == null;

  /// Monthly first.
  List<ProPackage> get packages => <ProPackage>[?monthly, ?yearly];
}

/// How a purchase or restore ended on the store's side. Pro itself comes from
/// the server.
enum PurchaseOutcome { purchased, cancelled, pending }

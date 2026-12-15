import 'package:flutter/services.dart';
import 'package:foresight/core/services/purchases_service.dart';
import 'package:foresight/core/utils/logger.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

/// RevenueCat's calls, behind a seam so [RevenueCatPurchasesService] can be
/// tested without the store.
abstract interface class RevenueCatGateway {
  Future<void> configure({required String apiKey, required String appUserId});

  Future<void> logIn(String appUserId);

  Future<Offerings> offerings();

  Future<void> purchase(Package package);

  Future<void> restore();
}

/// RevenueCat's static API.
final class PurchasesFlutterGateway implements RevenueCatGateway {
  const PurchasesFlutterGateway();

  // Platform one-liners: covered by the manual device check, not unit tests.
  @override
  Future<void> configure({required String apiKey, required String appUserId}) =>
      Purchases.configure(
        PurchasesConfiguration(apiKey)..appUserID = appUserId,
      );

  @override
  Future<void> logIn(String appUserId) => Purchases.logIn(appUserId);

  @override
  Future<Offerings> offerings() => Purchases.getOfferings();

  @override
  Future<void> purchase(Package package) =>
      Purchases.purchase(PurchaseParams.package(package));

  @override
  Future<void> restore() => Purchases.restorePurchases();
}

/// The Pro store through RevenueCat over Play Billing (Sprint 5 spec §1), in
/// a build given RevenueCat's public SDK key. RevenueCat knows the account
/// by its opaque id only. Prices are the store's text; Pro itself is what the
/// server's `/me` says. Never throws, and logs no ids.
final class RevenueCatPurchasesService implements PurchasesService {
  RevenueCatPurchasesService({
    required this._apiKey,
    this._gateway = const PurchasesFlutterGateway(),
    this._logger = const SilentLogger(),
  });

  final String _apiKey;
  final RevenueCatGateway _gateway;
  final AppLogger _logger;

  bool _configured = false;
  int _generation = 0;

  /// Forget the account and its offering immediately on session end.
  /// The next account must identify with the SDK before any store action.
  void clearSession() {
    _generation++;
    _signedIn = null;
    _wanted = null;
    _offered.clear();
  }

  /// The account the app last asked for.
  String? _wanted;

  /// The account the store is signed in as; null until it is configured.
  String? _signedIn;

  /// The last offering's packages by id, which [buy] needs.
  final Map<String, Package> _offered = <String, Package>{};

  @override
  Future<void> identify(String accountId) async {
    if (_wanted != accountId) clearSession();
    _wanted = accountId;
    if (accountId == _signedIn) return;
    final generation = _generation;
    try {
      if (!_configured) {
        await _gateway.configure(apiKey: _apiKey, appUserId: accountId);
        _configured = true;
      } else {
        await _gateway.logIn(accountId);
      }
      if (_generation == generation) _signedIn = accountId;
    } on Object catch (error) {
      _logger.warning('store sign-in failed: ${_describe(error)}');
    }
  }

  @override
  Future<List<ProPackage>> packages() async {
    if (!_ready) return const <ProPackage>[];
    final generation = _generation;
    try {
      final offering = (await _gateway.offerings()).current;
      if (generation != _generation) return const <ProPackage>[];
      _offered.clear();
      final packages = <ProPackage>[];
      for (final package in offering?.availablePackages ?? const <Package>[]) {
        final plan = switch (package.packageType) {
          PackageType.monthly => ProPlan.monthly,
          PackageType.annual => ProPlan.yearly,
          _ => null,
        };
        if (plan == null) continue;
        _offered[package.identifier] = package;
        packages.add(
          ProPackage(
            id: package.identifier,
            productId: package.storeProduct.identifier,
            plan: plan,
            priceText: package.storeProduct.priceString,
          ),
        );
      }
      return packages;
    } on Object catch (error) {
      _logger.warning('store offerings failed: ${_describe(error)}');
      return const <ProPackage>[];
    }
  }

  @override
  Future<PurchaseOutcome> buy(ProPackage package) async {
    final offered = _offered[package.id];
    // A purchase must never go to an account other than the user's.
    if (offered == null ||
        offered.storeProduct.identifier != package.productId ||
        !_ready) {
      return PurchaseOutcome.failed;
    }
    try {
      await _gateway.purchase(offered);
      return PurchaseOutcome.completed;
    } on Object catch (error) {
      return _failed('purchase', error);
    }
  }

  @override
  Future<PurchaseOutcome> restore() async {
    if (!_ready) return PurchaseOutcome.failed;
    try {
      await _gateway.restore();
      return PurchaseOutcome.completed;
    } on Object catch (error) {
      return _failed('restore', error);
    }
  }

  bool get _ready => _signedIn != null && _signedIn == _wanted;

  /// Backing out of the store's sheet is a cancel; anything else fails.
  PurchaseOutcome _failed(String step, Object error) {
    if (_code(error) == PurchasesErrorCode.purchaseCancelledError) {
      return PurchaseOutcome.cancelled;
    }
    _logger.warning('store $step failed: ${_describe(error)}');
    return PurchaseOutcome.failed;
  }

  /// The store's error code; null for any other error, or a code the store
  /// does not define.
  static PurchasesErrorCode? _code(Object error) {
    if (error is! PlatformException) return null;
    try {
      return PurchasesErrorHelper.getErrorCode(error);
    } on Object {
      return null;
    }
  }

  /// The store's error code, or the error's type: never its message, which
  /// can carry ids.
  static String _describe(Object error) =>
      _code(error)?.name ?? '${error.runtimeType}';
}

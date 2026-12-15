import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/services/purchases_service.dart';
import 'package:foresight/core/services/revenuecat_purchases_service.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

import '../../helpers/recording_logger.dart';

const _key = 'sample-public-sdk-key';
const _first = 'acc_sample_1';
const _second = 'acc_sample_2';

Package _package(String id, PackageType type, String product) => Package(
  id,
  type,
  StoreProduct(product, 'Sample', 'Sample', 1, 'Store price $id', 'USD'),
  const PresentedOfferingContext('default', null, null),
);

final Package _monthly = _package(
  r'$rc_monthly',
  PackageType.monthly,
  'pro_monthly',
);
final Package _annual = _package(
  r'$rc_annual',
  PackageType.annual,
  'pro_yearly',
);
final Package _weekly = _package(
  r'$rc_weekly',
  PackageType.weekly,
  'pro_weekly',
);

Offerings _offer(List<Package> packages) {
  final offering = Offering(
    'default',
    'Pro',
    const <String, Object>{},
    packages,
  );
  return Offerings(<String, Offering>{'default': offering}, current: offering);
}

PlatformException _storeError(PurchasesErrorCode code) =>
    PlatformException(code: '${code.index}', message: 'about $_first');

/// RevenueCat as the service sees it.
final class _Store implements RevenueCatGateway {
  final List<String> calls = <String>[];
  Offerings offer = _offer(<Package>[_monthly, _annual, _weekly]);
  Exception? failure;

  void _call(String call) {
    calls.add(call);
    if (failure case final failure?) throw failure;
  }

  @override
  Future<void> configure({
    required String apiKey,
    required String appUserId,
  }) async => _call('configure $apiKey $appUserId');

  @override
  Future<void> logIn(String appUserId) async => _call('logIn $appUserId');

  @override
  Future<Offerings> offerings() async {
    _call('offerings');
    return offer;
  }

  @override
  Future<void> purchase(Package package) async =>
      _call('purchase ${package.identifier}');

  @override
  Future<void> restore() async => _call('restore');
}

void main() {
  late _Store store;
  late RecordingLogger logger;
  late RevenueCatPurchasesService purchases;

  setUp(() {
    store = _Store();
    logger = RecordingLogger();
    purchases = RevenueCatPurchasesService(
      apiKey: _key,
      gateway: store,
      logger: logger,
    );
  });

  Future<ProPackage> offered(ProPlan plan) async =>
      (await purchases.packages()).firstWhere((p) => p.plan == plan);

  test('ending a session drops the account and the last offer', () async {
    await purchases.identify(_first);
    final monthly = await offered(ProPlan.monthly);
    purchases.clearSession();
    expect(await purchases.restore(), PurchaseOutcome.failed);
    expect(await purchases.packages(), isEmpty);
    await purchases.identify(_second);
    expect(await purchases.buy(monthly), PurchaseOutcome.failed);
    expect(store.calls.last, 'logIn $_second');
  });

  test('before identify, nothing is on offer and nothing is bought', () async {
    expect(await purchases.packages(), isEmpty);
    expect(
      await purchases.buy(
        const ProPackage(
          id: r'$rc_monthly',
          productId: 'pro_monthly',
          plan: ProPlan.monthly,
          priceText: 'Store price',
        ),
      ),
      PurchaseOutcome.failed,
    );
    expect(await purchases.restore(), PurchaseOutcome.failed);
    expect(store.calls, isEmpty);
  });

  test('identify configures once with the opaque id, then logs in a new '
      'account', () async {
    await purchases.identify(_first);
    await purchases.identify(_first);
    await purchases.identify(_second);

    expect(store.calls, <String>['configure $_key $_first', 'logIn $_second']);
  });

  test("the current offering's monthly and annual packages, with the "
      "store's price text", () async {
    await purchases.identify(_first);

    final packages = await purchases.packages();

    expect(
      packages.map((p) => (p.id, p.productId, p.plan, p.priceText)),
      <(String, String, ProPlan, String)>[
        (
          r'$rc_monthly',
          'pro_monthly',
          ProPlan.monthly,
          r'Store price $rc_monthly',
        ),
        (
          r'$rc_annual',
          'pro_yearly',
          ProPlan.yearly,
          r'Store price $rc_annual',
        ),
      ],
    );
  });

  test('no current offering, or the store failing: nothing on offer', () async {
    await purchases.identify(_first);
    store.offer = const Offerings(<String, Offering>{});
    expect(await purchases.packages(), isEmpty);

    store
      ..offer = _offer(<Package>[_monthly])
      ..failure = Exception('offline');
    expect(await purchases.packages(), isEmpty);
  });

  test(
    'buy completes, is cancelled when the user backs out, or fails',
    () async {
      await purchases.identify(_first);
      final monthly = await offered(ProPlan.monthly);

      expect(await purchases.buy(monthly), PurchaseOutcome.completed);
      store.failure = _storeError(PurchasesErrorCode.purchaseCancelledError);
      expect(await purchases.buy(monthly), PurchaseOutcome.cancelled);
      store.failure = _storeError(PurchasesErrorCode.storeProblemError);
      expect(await purchases.buy(monthly), PurchaseOutcome.failed);
      store.failure = Exception('offline');
      expect(await purchases.buy(monthly), PurchaseOutcome.failed);

      expect(store.calls.where((c) => c.startsWith('purchase')), hasLength(4));
    },
  );

  test('buy takes only a package from the last offering', () async {
    await purchases.identify(_first);
    await purchases.packages();

    final outcome = await purchases.buy(
      const ProPackage(
        id: r'$rc_weekly',
        productId: 'pro_weekly',
        plan: ProPlan.monthly,
        priceText: 'Store price',
      ),
    );

    expect(outcome, PurchaseOutcome.failed);
    expect(store.calls.where((c) => c.startsWith('purchase')), isEmpty);
  });

  test('restore completes or fails', () async {
    await purchases.identify(_first);

    expect(await purchases.restore(), PurchaseOutcome.completed);
    store.failure = _storeError(PurchasesErrorCode.networkError);
    expect(await purchases.restore(), PurchaseOutcome.failed);
  });

  test('a code the store does not define fails and logs the type', () async {
    await purchases.identify(_first);
    store.failure = PlatformException(code: '-1', message: 'about $_first');

    expect(await purchases.restore(), PurchaseOutcome.failed);
    expect(logger.lines.single, contains('PlatformException'));
    expect(logger.lines.single, isNot(contains(_first)));
  });

  test('a failed switch of account blocks buying and restoring, so nothing '
      'goes to the previous account', () async {
    await purchases.identify(_first);
    final monthly = await offered(ProPlan.monthly);

    store.failure = Exception('offline');
    await purchases.identify(_second);
    store.failure = null;

    expect(await purchases.buy(monthly), PurchaseOutcome.failed);
    expect(await purchases.restore(), PurchaseOutcome.failed);
    await purchases.identify(_second);
    expect(await purchases.buy(monthly), PurchaseOutcome.failed);
    expect(
      await purchases.buy(await offered(ProPlan.monthly)),
      PurchaseOutcome.completed,
    );
    expect(store.calls.where((c) => !c.startsWith('offerings')), <String>[
      'configure $_key $_first',
      'logIn $_second',
      'logIn $_second',
      r'purchase $rc_monthly',
    ]);
  });

  test(
    'a failed configure leaves the store off until the next identify',
    () async {
      store.failure = Exception('offline');
      await purchases.identify(_first);
      store.failure = null;

      expect(await purchases.packages(), isEmpty);
      await purchases.identify(_first);
      expect(await purchases.packages(), hasLength(2));
      expect(store.calls.first, 'configure $_key $_first');
      expect(store.calls[1], 'configure $_key $_first');
    },
  );

  test('the logs give error codes, never ids or messages', () async {
    await purchases.identify(_first);
    final monthly = await offered(ProPlan.monthly);
    store.failure = _storeError(PurchasesErrorCode.storeProblemError);

    await purchases.buy(monthly);
    await purchases.identify(_second);

    expect(logger.lines, hasLength(2));
    expect(logger.lines.join('\n'), contains('storeProblemError'));
    expect(logger.lines.join('\n'), isNot(contains('acc_sample')));
  });

  test('by default it reaches RevenueCat through its gateway', () {
    expect(const PurchasesFlutterGateway(), isA<RevenueCatGateway>());
    expect(RevenueCatPurchasesService(apiKey: _key), isA<PurchasesService>());
  });
}

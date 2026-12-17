import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/security/rasp_service.dart';
import 'package:foresight/core/services/analytics_service.dart';
import 'package:foresight/core/services/purchases_service.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/account.dart';
import 'package:foresight/data/repositories/account_repository.dart';
import 'package:foresight/modules/pro/paywall_source.dart';
import 'package:foresight/modules/pro/pro_view_model.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/app_lifecycle.dart';
import '../../helpers/fake_dialog_service.dart';
import '../../helpers/fake_market_repository.dart';
import '../../helpers/fake_navigation_service.dart';
import '../../helpers/fake_purchases_service.dart';
import '../../helpers/fake_rasp_service.dart';
import '../../helpers/fake_session_manager.dart';
import '../../helpers/recording_analytics_service.dart';

class PaywallAccounts extends Mock implements AccountRepository;

/// A signed-in sample account.
Account sampleAccount({bool isPro = false}) => Account(
  id: 'usr_sample_1',
  region: 'US',
  isPro: isPro,
  disclosures: const Disclosures(currentVersion: 'v1', acceptedVersion: 'v1'),
);

/// The config of a store that sells the sample products.
FakeConfigRepository proConfig() => FakeConfigRepository(
  proProductIds: <String>[for (final p in samplePackages) p.productId],
  subscriptionTerms: 'Sample subscription terms',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeRaspService rasp;
  late PaywallAccounts account;
  late FakeConfigRepository config;
  late FakePurchasesService purchases;
  late FakeSessionManager session;
  late FakeNavigationService navigation;
  late FakeDialogService dialog;
  late RecordingAnalyticsService analytics;
  late List<Duration> waits;

  /// What each `/me` read after a purchase answers, in turn; then not Pro.
  late List<Result<Account>> reads;

  setUp(() {
    rasp = FakeRaspService();
    account = PaywallAccounts();
    reads = <Result<Account>>[];
    when(() => account.me())
        .thenAnswer((_) async => Ok<Account>(sampleAccount()));
    when(() => account.me(refresh: true)).thenAnswer(
      (_) async =>
          reads.isEmpty ? Ok<Account>(sampleAccount()) : reads.removeAt(0),
    );
    config = proConfig();
    purchases = FakePurchasesService();
    session = FakeSessionManager(isAuthenticated: true, isPro: true);
    navigation = FakeNavigationService();
    dialog = FakeDialogService();
    analytics = RecordingAnalyticsService();
    waits = <Duration>[];
  });

  tearDown(() => session.close());
  tearDown(() => rasp.close());

  ProViewModel make({PaywallSource? source = PaywallSource.profile}) =>
      ProViewModel(
        source: source,
        account: account,
        config: config,
        rasp: rasp,
        purchases: purchases,
        session: session,
        navigation: navigation,
        dialog: dialog,
        analytics: analytics,
        wait: (duration) async => waits.add(duration),
      );

  Future<ProViewModel> ready({
    PaywallSource? source = PaywallSource.profile,
  }) async {
    final viewModel = make(source: source)..onReady();
    await pumpEventQueue();
    return viewModel;
  }

  ProOffer offer(ProViewModel viewModel) => switch (viewModel.state.value) {
    ViewData(data: final ProOffer offer) => offer,
    final other => throw StateError('$other'),
  };

  test('a known compromise blocks the store before identification', () async {
    rasp.emit(SecuritySignal.hooks);
    final vm = await ready();
    expect(vm.state.value, isA<ViewFailure<Paywall>>());
    expect(purchases.calls, isEmpty);
  });

  test(
    'a new threat blocks even a tap before the stream delivers it',
    () async {
      final vm = await ready();
      rasp.emit(SecuritySignal.appIntegrity);
      await vm.subscribe();
      await vm.restore();
      await pumpEventQueue();
      expect(vm.selected.value, isNull);
      expect(vm.state.value, isA<ViewFailure<Paywall>>());
      expect(purchases.calls, ['identify usr_sample_1', 'packages']);
      vm.onClose();
    },
  );

  test('the offer: the /config products, store prices and terms', () async {
    purchases.offer = <ProPackage>[
      ...samplePackages,
      const ProPackage(
        id: 'other',
        productId: 'not_listed',
        plan: ProPlan.monthly,
        priceText: 'Store price C',
      ),
    ];
    final viewModel = await ready();

    expect(offer(viewModel).packages, samplePackages);
    expect(offer(viewModel).terms, 'Sample subscription terms');
    expect(viewModel.selected.value, samplePackages.first);
    expect(purchases.calls, <String>['identify usr_sample_1', 'packages']);
    expect(session.isPro, isFalse);
    expect(analytics.events.single, isA<PaywallViewed>());
    expect(analytics.events.single.parameters, <String, Object>{
      'source': 'profile',
    });
  });

  test('Pro already on: Pro is on, and the store is not asked', () async {
    session.isPro = false;
    when(() => account.me())
        .thenAnswer((_) async => Ok<Account>(sampleAccount(isPro: true)));
    final viewModel = await ready(source: null);

    expect((viewModel.state.value as ViewData<Paywall>).data, isA<ProOn>());
    expect(purchases.calls, isEmpty);
    expect(session.isPro, isTrue);
    expect(analytics.events, isEmpty);
  });

  test('no store, no listed product or no terms: not available', () async {
    Future<void> expectUnavailable() async {
      final viewModel = await ready();
      expect(viewModel.state.value, isA<ViewEmpty<Paywall>>());
    }

    purchases.offer = const <ProPackage>[];
    await expectUnavailable();
    purchases.offer = samplePackages;
    config.proProductIds = const <String>[];
    await expectUnavailable();
    config = proConfig()..subscriptionTerms = null;
    await expectUnavailable();
    config = proConfig()..subscriptionTerms = '  ';
    await expectUnavailable();
  });

  test('a failed read of /me or /config can be tried again', () async {
    when(() => account.me())
        .thenAnswer((_) async => const Err<Account>(NetworkFailure()));
    final viewModel = await ready();
    expect(viewModel.state.value, isA<ViewFailure<Paywall>>());

    when(() => account.me())
        .thenAnswer((_) async => Ok<Account>(sampleAccount()));
    config.failure = const NetworkFailure();
    await viewModel.load();
    expect(viewModel.state.value, isA<ViewFailure<Paywall>>());

    config.failure = null;
    await viewModel.load();
    expect(offer(viewModel).packages, samplePackages);
  });

  test('Subscribe: Pro on at the first read says so and goes back', () async {
    reads.add(Ok<Account>(sampleAccount(isPro: true)));
    final viewModel = await ready();

    await viewModel.subscribe();

    expect(purchases.calls.last, 'buy monthly');
    expect(analytics.events.last, isA<ProPurchased>());
    expect(analytics.events.last.parameters, <String, Object>{
      'plan': 'monthly',
    });
    expect(dialog.messages, <String>['pro.welcome']);
    expect(navigation.calls.single.method, 'back');
    expect(session.isPro, isTrue);
    expect(waits, isEmpty);
    expect(viewModel.busy.value, isFalse);
    expect((viewModel.state.value as ViewData<Paywall>).data, isA<ProOn>());
  });

  test('Pro on at the third read, two seconds apart', () async {
    reads.addAll(<Result<Account>>[
      Ok<Account>(sampleAccount()),
      const Err<Account>(NetworkFailure()),
      Ok<Account>(sampleAccount(isPro: true)),
    ]);
    final viewModel = await ready();

    await viewModel.subscribe();

    expect(waits, <Duration>[ProViewModel.gap, ProViewModel.gap]);
    expect(dialog.messages, <String>['pro.welcome']);
  });

  for (final close in [false, true]) {
    testWidgets('confirmation waits for resume, close before resume: $close', (
      tester,
    ) async {
      final vm = make()..onReady();
      await tester.pump();
      reads.add(Ok<Account>(sampleAccount(isPro: true)));
      background(tester);
      final restore = vm.restore();
      await tester.pump(const Duration(minutes: 1));
      expect(reads, hasLength(1));
      if (close) vm.onClose();
      foreground(tester);
      await tester.pump();
      await restore;
      expect(reads, hasLength(close ? 1 : 0));
      if (!close) vm.onClose();
    });
  }

  testWidgets('a signed-out paywall drops a pending confirmation', (
    tester,
  ) async {
    final vm = make()..onReady();
    await tester.pump();
    background(tester);
    final restore = vm.restore();
    await tester.pump();
    session.isAuthenticated = false;
    foreground(tester);
    await tester.pump();
    await restore;
    verifyNever(() => account.me(refresh: true));
    expect(vm.busy.value, isFalse);
    vm.onClose();
  });

  test('still off after three reads: being confirmed', () async {
    final viewModel = await ready();

    await viewModel.subscribe();

    verify(() => account.me(refresh: true)).called(ProViewModel.reads);
    expect(dialog.messages, <String>['pro.confirming']);
    expect(navigation.calls, isEmpty);
    expect(viewModel.busy.value, isFalse);
    expect(offer(viewModel).packages, samplePackages);
  });

  test('Subscribe buys the package picked', () async {
    final viewModel = await ready();

    viewModel
      ..select(samplePackages.last)
      ..select(null);
    await viewModel.subscribe();

    expect(purchases.calls, contains('buy yearly'));
    expect(analytics.events.last.parameters, <String, Object>{
      'plan': 'yearly',
    });
  });

  test('a cancelled purchase changes nothing; a failed one says so', () async {
    purchases.buyOutcome = PurchaseOutcome.cancelled;
    final viewModel = await ready();

    await viewModel.subscribe();
    expect(dialog.messages, isEmpty);
    expect(viewModel.busy.value, isFalse);

    purchases.buyOutcome = PurchaseOutcome.failed;
    await viewModel.subscribe();

    expect(dialog.messages, <String>['pro.purchase_failed']);
    expect(analytics.events.whereType<ProPurchased>(), isEmpty);
    verifyNever(() => account.me(refresh: true));
  });

  test(
    'a second Subscribe or a Restore while one is on its way waits',
    () async {
      final viewModel = await ready();
      final hold = purchases.hold = Completer<void>();

      final first = viewModel.subscribe();
      await viewModel.subscribe();
      await viewModel.restore();
      expect(viewModel.busy.value, isTrue);
      hold.complete();
      await first;

      expect(
        purchases.calls.where((call) => call.startsWith('buy')),
        hasLength(1),
      );
      expect(purchases.calls, isNot(contains('restore')));
    },
  );

  test('Restore reads /me like a purchase, without ProPurchased', () async {
    reads.add(Ok<Account>(sampleAccount(isPro: true)));
    final viewModel = await ready();

    await viewModel.restore();

    expect(purchases.calls.last, 'restore');
    expect(dialog.messages, <String>['pro.welcome']);
    expect(analytics.events.whereType<ProPurchased>(), isEmpty);
  });

  test('a failed restore says so; a cancelled one changes nothing', () async {
    purchases.restoreOutcome = PurchaseOutcome.cancelled;
    final viewModel = await ready();

    await viewModel.restore();
    expect(dialog.messages, isEmpty);

    purchases.restoreOutcome = PurchaseOutcome.failed;
    await viewModel.restore();

    expect(dialog.messages, <String>['pro.restore_failed']);
    expect(viewModel.busy.value, isFalse);
  });

  test('closed: late answers change nothing', () async {
    final viewModel = make()
      ..onReady()
      ..onClose();
    await pumpEventQueue();

    expect(viewModel.state.value, isA<ViewLoading<Paywall>>());
    await viewModel.subscribe();
    await viewModel.restore();
    expect(purchases.calls, isEmpty);

    final open = await ready();
    final hold = purchases.hold = Completer<void>();
    final buying = open.subscribe();
    open.onClose();
    hold.complete();
    await buying;
    expect(dialog.messages, isEmpty);
    verifyNever(() => account.me(refresh: true));

    make()
      ..onClose()
      ..onReady();
    await pumpEventQueue();
    expect(analytics.events.whereType<PaywallViewed>(), hasLength(2));
  });
}

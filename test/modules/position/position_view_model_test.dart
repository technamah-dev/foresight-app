import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/app/widgets/points_text.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/points.dart';
import 'package:foresight/data/models/practice.dart';
import 'package:foresight/modules/position/position_view_model.dart';

import '../../helpers/app_lifecycle.dart';
import '../../helpers/fake_dialog_service.dart';
import '../../helpers/fake_market_repository.dart';
import '../../helpers/fake_navigation_service.dart';
import '../../helpers/fake_trading_repository.dart';
import '../../helpers/recording_analytics_service.dart';
import '../market_detail/market_detail_view_model_test.dart'
    show detail, ticker;
import '../trade_sheet/trade_sheet_view_model_test.dart' show CountingKeys;

/// A position in [ticker]: open 100 Yes shares at 0.42 by default.
PracticePosition position({
  MarketSide side = MarketSide.yes,
  PositionStatus status = PositionStatus.open,
  MarketSide? result,
}) =>
    samplePosition(ticker: ticker, side: side, status: status, result: result);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeTradingRepository trading;
  late FakeMarketRepository markets;
  late FakeNavigationService navigation;
  late FakeDialogService dialog;
  late RecordingAnalyticsService analytics;
  late CountingKeys keys;

  PositionViewModel make({String? id = ticker}) {
    final viewModel = PositionViewModel(
      ticker: id,
      trading: trading,
      markets: markets,
      navigation: navigation,
      dialog: dialog,
      analytics: analytics,
      keys: keys,
    );
    addTearDown(viewModel.onClose);
    return viewModel;
  }

  Future<PositionViewModel> ready() async {
    final viewModel = make()..onReady();
    await pumpEventQueue();
    return viewModel;
  }

  PracticePosition? shown(PositionViewModel viewModel) =>
      switch (viewModel.state.value) {
        ViewData<PracticePosition>(:final data) => data,
        _ => null,
      };

  setUp(() {
    trading = FakeTradingRepository()
      ..onPosition = ((_) => Ok<PracticePosition?>(position()));
    markets = FakeMarketRepository()
      ..onDetail = ((_) => Ok<MarketDetail>(detail()));
    navigation = FakeNavigationService();
    dialog = FakeDialogService();
    analytics = RecordingAnalyticsService();
    keys = CountingKeys();
  });

  testWidgets('refresh pauses in the background and stops on close', (
    tester,
  ) async {
    final viewModel = make()..onReady();
    await expectForegroundRefresh(
      tester,
      reads: () => trading.positionCalls.length,
      close: viewModel.onClose,
    );
  });

  testWidgets('refresh pauses while another page covers it', (tester) async {
    await expectCoveredPause(
      tester,
      reads: () => trading.positionCalls.length,
      open: ({required coveredFirst}) {
        final viewModel = make();
        if (coveredFirst) viewModel.pauseUpdates();
        viewModel.onReady();
        return (
          pause: viewModel.pauseUpdates,
          resume: viewModel.resumeUpdates,
          close: viewModel.onClose,
        );
      },
    );
  });

  test('a ticker that is not one is "not found", with nothing sent', () async {
    final viewModel = make(id: null)..onReady();
    await viewModel.load();
    await viewModel.reload();
    await viewModel.sellEarly();
    await viewModel.buyMore();
    viewModel.openMarket();

    expect(
      viewModel.state.value,
      isA<ViewFailure<PracticePosition>>().having(
        (state) => state.failure,
        'failure',
        isA<NotFoundFailure>(),
      ),
    );
    expect(trading.positionCalls, isEmpty);
    expect(markets.detailCalls, isEmpty);
    expect(dialog.confirms, isEmpty);
    expect(navigation.calls, isEmpty);

    viewModel.openMarkets();
    expect(navigation.calls, <NavigationCall>[
      (method: 'backTo', route: Routes.markets, arguments: null),
      (method: 'offAllNamed', route: Routes.markets, arguments: null),
    ]);
    navigation
      ..calls.clear()
      ..openRoutes.add(Routes.markets);
    viewModel.openMarkets();
    expect(navigation.calls.single.method, 'backTo');
  });

  test("loads the position and the market's title", () async {
    final viewModel = make()..onReady();
    expect(viewModel.state.value, isA<ViewLoading<PracticePosition>>());
    await pumpEventQueue();

    expect(shown(viewModel)?.isOpen, isTrue);
    expect(shown(viewModel)?.contracts, 100);
    expect(viewModel.title.value, detail().market.title);
    expect(viewModel.stale.value, isFalse);
    expect(trading.positionCalls, <String>[ticker]);
  });

  test('a failed title read keeps the ticker; a late one is dropped', () async {
    markets.onDetail = (_) => const Err<MarketDetail>(NetworkFailure());
    expect((await ready()).title.value, isNull);

    markets.holdDetail = true;
    final viewModel = make()..onReady();
    await pumpEventQueue();
    viewModel.onClose();
    markets.heldDetails.single.complete(Ok<MarketDetail>(detail()));
    await pumpEventQueue();
    expect(viewModel.title.value, isNull);
  });

  test('no position: empty, and View market leads to the market', () async {
    trading.onPosition = (_) => const Ok<PracticePosition?>(null);
    final viewModel = await ready();

    expect(viewModel.state.value, isA<ViewEmpty<PracticePosition>>());
    viewModel.openMarket();
    expect(navigation.calls, <NavigationCall>[
      (method: 'backTo', route: Routes.marketDetailOf(ticker), arguments: null),
      (
        method: 'offNamed',
        route: Routes.marketDetailOf(ticker),
        arguments: null,
      ),
    ]);

    navigation
      ..calls.clear()
      ..openRoutes.add(Routes.marketDetailOf(ticker));
    viewModel.openMarket();
    expect(navigation.calls.single.method, 'backTo');
  });

  test('a settled position gives way to the payout, and stops loading', () {
    fakeAsync((async) {
      trading.onPosition = (_) => Ok<PracticePosition?>(
        position(status: PositionStatus.settled, result: MarketSide.yes),
      );
      final viewModel = make()..onReady();
      async.flushMicrotasks();

      expect(navigation.calls, <NavigationCall>[
        (method: 'offNamed', route: Routes.payoutOf(ticker), arguments: null),
      ]);
      expect(async.periodicTimerCount, 0);
      unawaited(viewModel.load());
      async
        ..elapse(const Duration(minutes: 1))
        ..flushMicrotasks();
      expect(trading.positionCalls, hasLength(1));
    });
  });

  test('a failed load shows the error, and Retry loads', () async {
    trading.onPosition = (_) => const Err<PracticePosition?>(NetworkFailure());
    final viewModel = await ready();
    expect(
      viewModel.state.value,
      isA<ViewFailure<PracticePosition>>().having(
        (state) => state.failure,
        'failure',
        isA<NetworkFailure>(),
      ),
    );

    // Pull to refresh with nothing on screen changes nothing.
    await viewModel.reload();
    expect(viewModel.state.value, isA<ViewFailure<PracticePosition>>());

    trading.onPosition = (_) => Ok<PracticePosition?>(position());
    await viewModel.load();
    expect(shown(viewModel), isNotNull);
  });

  test('an open position refreshes every 15 s; a failure marks it stale', () {
    fakeAsync((async) {
      final viewModel = make()..onReady();
      async.flushMicrotasks();
      expect(trading.positionCalls, hasLength(1));

      async.elapse(PositionViewModel.defaultRefreshInterval);
      expect(trading.positionCalls, hasLength(2));

      trading.onPosition = (_) =>
          const Err<PracticePosition?>(NetworkFailure());
      async.elapse(PositionViewModel.defaultRefreshInterval);
      expect(viewModel.stale.value, isTrue);
      expect(shown(viewModel), isNotNull);

      trading.onPosition = (_) =>
          Ok<PracticePosition?>(position(side: MarketSide.no));
      async.elapse(PositionViewModel.defaultRefreshInterval);
      expect(viewModel.stale.value, isFalse);
      expect(shown(viewModel)?.side, MarketSide.no);

      viewModel.onClose();
      async.elapse(const Duration(minutes: 1));
      expect(trading.positionCalls, hasLength(4));
    });
  });

  test('a closed position, or none, is not refreshed', () {
    fakeAsync((async) {
      trading.onPosition = (_) =>
          Ok<PracticePosition?>(position(status: PositionStatus.closed));
      final viewModel = make()..onReady();
      async.flushMicrotasks();
      expect(shown(viewModel)?.isOpen, isFalse);

      async.elapse(const Duration(minutes: 1));
      expect(trading.positionCalls, hasLength(1));
    });
  });

  test('an answer that comes after a newer one is dropped', () async {
    trading.holdPosition = true;
    final viewModel = make()..onReady();
    await pumpEventQueue();
    unawaited(viewModel.reload());
    await pumpEventQueue();

    trading.heldPositions[1].complete(
      Ok<PracticePosition?>(position(side: MarketSide.no)),
    );
    await pumpEventQueue();
    trading.heldPositions[0].complete(Ok<PracticePosition?>(position()));
    await pumpEventQueue();

    expect(shown(viewModel)?.side, MarketSide.no);
  });

  test('answers after the page closed are dropped', () async {
    trading.holdPosition = true;
    final viewModel = make()..onReady();
    await pumpEventQueue();
    viewModel.onClose();
    trading.heldPositions.single.complete(Ok<PracticePosition?>(position()));
    await pumpEventQueue();

    expect(viewModel.state.value, isA<ViewLoading<PracticePosition>>());
  });

  test('onReady after the page closed starts nothing', () {
    fakeAsync((async) {
      make()
        ..onClose()
        ..onReady();
      async.elapse(const Duration(minutes: 1));

      expect(trading.positionCalls, isEmpty);
      expect(markets.detailCalls, isEmpty);
      expect(async.periodicTimerCount, 0);
    });
  });

  group('Sell early', () {
    test('asks with the value, then sells and shows the sale', () {
      fakeAsync((async) {
        final viewModel = make()..onReady();
        async.flushMicrotasks();
        unawaited(viewModel.sellEarly());
        async.flushMicrotasks();

        final asked = dialog.confirms.single;
        expect(asked.titleKey, 'position.sell_title');
        expect(asked.messageKey, 'position.sell_message');
        expect(asked.confirmKey, 'position.sell_confirm');
        expect(asked.messageParams, <String, String>{
          'value': PointsText.amount(Points.whole(43)),
        });
        expect(trading.closeCalls.single, (
          ticker: ticker,
          idempotencyKey: 'key-1',
        ));
        expect(viewModel.sold.value?.realizedPnl, Points.whole(1));
        expect(viewModel.selling.value, isFalse);
        expect(analytics.names, <String>['position_closed']);

        // The page shows the sale now: nothing more to read.
        unawaited(viewModel.reload());
        async.elapse(const Duration(minutes: 1));
        expect(trading.positionCalls, hasLength(1));
      });
    });

    test('a no, or a page closed while asking, sells nothing', () async {
      dialog.confirmAnswer = false;
      await (await ready()).sellEarly();
      expect(trading.closeCalls, isEmpty);

      dialog.confirmAnswer = true;
      final viewModel = await ready();
      final selling = viewModel.sellEarly();
      viewModel.onClose();
      await selling;
      expect(trading.closeCalls, isEmpty);
    });

    test('while selling: no refresh, no second sale, no Buy more', () {
      fakeAsync((async) {
        trading.holdClose = true;
        final viewModel = make()..onReady();
        async.flushMicrotasks();
        unawaited(viewModel.sellEarly());
        async.flushMicrotasks();
        expect(viewModel.selling.value, isTrue);

        unawaited(viewModel.sellEarly());
        unawaited(viewModel.buyMore());
        async.elapse(PositionViewModel.defaultRefreshInterval);
        expect(dialog.confirms, hasLength(1));
        expect(navigation.calls, isEmpty);
        expect(trading.positionCalls, hasLength(1));

        trading.heldCloses.single.complete(
          Ok<ClosedPosition>(
            ClosedPosition(
              ticker: ticker,
              side: MarketSide.yes,
              contracts: 100,
              exitPrice: position().currentPrice!,
              proceeds: Points.whole(43),
              realizedPnl: Points.whole(1),
              fee: Points.zero,
              closedAt: DateTime.utc(2026, 12, 12),
            ),
          ),
        );
        async.flushMicrotasks();
        expect(viewModel.sold.value, isNotNull);
      });
    });

    test(
      'a failure that may not have reached the server keeps the key',
      () async {
        trading.onClose = (_) => const Err<ClosedPosition>(NetworkFailure());
        final viewModel = await ready();
        await viewModel.sellEarly();

        expect(viewModel.sellError.value, isA<NetworkFailure>());
        expect(viewModel.sold.value, isNull);
        expect(trading.positionCalls, hasLength(1));

        trading.onClose = FakeTradingRepository().onClose;
        await viewModel.sellEarly();
        expect(trading.closeCalls.map((call) => call.idempotencyKey), <String>[
          'key-1',
          'key-1',
        ]);
        expect(viewModel.sellError.value, isNull);
        expect(viewModel.sold.value, isNotNull);
      },
    );

    for (final failure in <AppFailure>[
      const TradeRejectedFailure.marketClosed(),
      const ValidationFailure(),
      const NotFoundFailure(),
    ]) {
      test(
        '${failure.runtimeType}: a new intent, the position read again',
        () async {
          trading.onClose = (_) => Err<ClosedPosition>(failure);
          final viewModel = await ready();
          await viewModel.sellEarly();
          await pumpEventQueue();

          expect(viewModel.sellError.value, same(failure));
          expect(trading.positionCalls, hasLength(2));

          await viewModel.sellEarly();
          expect(trading.closeCalls.last.idempotencyKey, 'key-2');
        },
      );
    }

    test('a refresh on its way when the sale lands is dropped', () async {
      final viewModel = await ready();
      trading.holdPosition = true;
      unawaited(viewModel.reload());
      await pumpEventQueue();
      await viewModel.sellEarly();

      trading.heldPositions.single.complete(
        Ok<PracticePosition?>(position(side: MarketSide.no)),
      );
      await pumpEventQueue();

      expect(shown(viewModel)?.side, MarketSide.yes);
      expect(viewModel.sold.value, isNotNull);
    });

    test('a sale answer after the page closed is dropped', () async {
      trading.holdClose = true;
      final viewModel = await ready();
      unawaited(viewModel.sellEarly());
      await pumpEventQueue();
      viewModel.onClose();
      trading.heldCloses.single.complete(
        const Err<ClosedPosition>(NetworkFailure()),
      );
      await pumpEventQueue();

      expect(viewModel.sellError.value, isNull);
      expect(analytics.events, isEmpty);
    });
  });

  group('Buy more', () {
    test(
      'opens the trade sheet on the side, then reads the position',
      () async {
        trading.onPosition = (_) =>
            Ok<PracticePosition?>(position(side: MarketSide.no));
        final viewModel = await ready();
        await viewModel.buyMore();

        expect(navigation.calls, <NavigationCall>[
          (
            method: 'toNamed',
            route: Routes.tradeSheetOf(ticker),
            arguments: MarketSide.no,
          ),
        ]);
        expect(trading.positionCalls, hasLength(2));
      },
    );

    test('makes a later sale a new intent', () async {
      trading.onClose = (_) => const Err<ClosedPosition>(NetworkFailure());
      final viewModel = await ready();
      await viewModel.sellEarly();
      expect(viewModel.sellError.value, isNotNull);

      await viewModel.buyMore();
      expect(viewModel.sellError.value, isNull);
      await viewModel.sellEarly();

      expect(trading.closeCalls.map((call) => call.idempotencyKey), <String>[
        'key-1',
        'key-2',
      ]);
    });

    test(
      'nothing without an open position, or after the page closed',
      () async {
        trading.onPosition = (_) => const Ok<PracticePosition?>(null);
        final none = await ready();
        await none.buyMore();
        await none.sellEarly();
        expect(navigation.calls, isEmpty);
        expect(dialog.confirms, isEmpty);

        trading.onPosition = (_) => Ok<PracticePosition?>(position());
        final viewModel = await ready();
        final buying = viewModel.buyMore();
        viewModel.onClose();
        await buying;
        expect(trading.positionCalls, hasLength(2));
      },
    );
  });

  test('Done goes back', () {
    make().done();

    expect(navigation.calls.single.method, 'back');
  });
}

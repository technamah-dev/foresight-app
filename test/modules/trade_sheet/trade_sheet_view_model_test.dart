import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/services/analytics_service.dart';
import 'package:foresight/core/utils/idempotency.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/orderbook.dart';
import 'package:foresight/data/models/points.dart';
import 'package:foresight/data/models/practice.dart';
import 'package:foresight/data/models/price.dart';
import 'package:foresight/modules/trade_sheet/trade_sheet_view_model.dart';

import '../../helpers/app_lifecycle.dart';
import '../../helpers/fake_market_repository.dart';
import '../../helpers/fake_navigation_service.dart';
import '../../helpers/fake_trading_repository.dart';
import '../../helpers/recording_analytics_service.dart';
import '../market_detail/market_detail_view_model_test.dart'
    show detail, ticker;

Orderbook book({Price? yesAsk, Price? noAsk}) => Orderbook(
  ticker: ticker,
  yesBids: const <OrderbookLevel>[],
  noBids: const <OrderbookLevel>[],
  impliedYesAsk: yesAsk,
  impliedNoAsk: noAsk,
);

/// Keys in order: key-1, key-2, …
class CountingKeys implements IdempotencyKeys {
  int made = 0;

  @override
  String next() => 'key-${++made}';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeMarketRepository markets;
  late FakeTradingRepository trading;
  late FakeNavigationService navigation;
  late RecordingAnalyticsService analytics;
  late CountingKeys keys;

  TradeSheetViewModel make({
    String? id = ticker,
    MarketSide side = MarketSide.yes,
  }) {
    final viewModel = TradeSheetViewModel(
      ticker: id,
      side: side,
      markets: markets,
      trading: trading,
      navigation: navigation,
      analytics: analytics,
      keys: keys,
    );
    addTearDown(viewModel.onClose);
    return viewModel;
  }

  Future<TradeSheetViewModel> ready({MarketSide side = MarketSide.yes}) async {
    final viewModel = make(side: side)..onReady();
    await pumpEventQueue();
    return viewModel;
  }

  setUp(() {
    markets = FakeMarketRepository()
      ..onDetail = ((_) => Ok<MarketDetail>(detail()))
      ..onOrderbook = ((_) =>
          Ok<Orderbook>(book(yesAsk: Price(4300), noAsk: Price(5900))));
    trading = FakeTradingRepository();
    navigation = FakeNavigationService();
    analytics = RecordingAnalyticsService();
    keys = CountingKeys();
  });

  testWidgets('refresh pauses in the background and stops on close', (
    tester,
  ) async {
    final viewModel = make()..onReady();
    await expectForegroundRefresh(
      tester,
      reads: () => markets.orderbookCalls.length,
      close: viewModel.onClose,
    );
  });

  testWidgets('refresh pauses while another page covers it', (tester) async {
    await expectCoveredPause(
      tester,
      reads: () => markets.orderbookCalls.length,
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
    await pumpEventQueue();

    expect(
      viewModel.market.value,
      isA<ViewFailure<MarketDetail>>().having(
        (state) => state.failure,
        'failure',
        isA<NotFoundFailure>(),
      ),
    );
    expect(markets.detailCalls, isEmpty);
    expect(markets.orderbookCalls, isEmpty);
    expect(trading.portfolioCalls, 0);
    await viewModel.load();
    await viewModel.confirm();
    expect(markets.detailCalls, isEmpty);
    expect(trading.orderCalls, isEmpty);

    viewModel.openMarkets();
    expect(navigation.calls.map((call) => call.method), <String>[
      'backTo',
      'offAllNamed',
    ]);
    expect(navigation.calls.last.route, Routes.markets);

    navigation
      ..calls.clear()
      ..openRoutes.add(Routes.markets);
    viewModel.openMarkets();
    expect(navigation.calls.single.method, 'backTo');
  });

  test(
    'opens on the side it was given, with market, ask and balance',
    () async {
      final viewModel = await ready(side: MarketSide.no);

      expect(viewModel.side.value, MarketSide.no);
      expect(viewModel.market.value, isA<ViewData<MarketDetail>>());
      expect(viewModel.ask, Price(5900));
      expect(viewModel.yesAsk.value, Price(4300));
      expect(viewModel.askLoaded.value, isTrue);
      expect(viewModel.balance.value, Points.whole(10000));
      expect(viewModel.amount, isNull);
      expect(viewModel.estimate, isNull);
      expect(viewModel.block, isNull);
      expect(viewModel.canConfirm, isFalse);
      expect(analytics.events.single, isA<TradeSheetOpened>());
      expect(analytics.events.single.parameters, <String, Object>{
        'ticker': ticker,
        'side': 'no',
      });
    },
  );

  test('a failed market load shows the error, and Retry tries again', () async {
    markets.onDetail = (_) => const Err<MarketDetail>(NetworkFailure());
    final viewModel = await ready();

    expect(viewModel.market.value, isA<ViewFailure<MarketDetail>>());
    expect(analytics.events, isEmpty);

    markets.onDetail = (_) => Ok<MarketDetail>(detail());
    await viewModel.load();

    expect(viewModel.market.value, isA<ViewData<MarketDetail>>());
    expect(analytics.names, <String>['trade_sheet_opened']);
  });

  test('a later failed load keeps the market on screen', () async {
    final viewModel = await ready();
    markets.onDetail = (_) => const Err<MarketDetail>(NetworkFailure());

    await viewModel.load(refresh: true);

    expect(viewModel.market.value, isA<ViewData<MarketDetail>>());
    expect(markets.detailCalls.last, (ticker, true));
    expect(analytics.events, hasLength(1), reason: 'opened once');
  });

  group('the amount', () {
    test('keeps digits only, no leading zeros, at most nine', () async {
      final viewModel = await ready();

      viewModel.setAmountText('0025');
      expect(viewModel.amountText.value, '25');
      viewModel.setAmountText('1,000 pts');
      expect(viewModel.amountText.value, '1000');
      viewModel.setAmountText('12345678901');
      expect(viewModel.amountText.value, '123456789');
      viewModel.setAmountText('0');
      expect(viewModel.amountText.value, '');
      expect(viewModel.amount, isNull);
    });

    test('a quick amount sets it', () async {
      final viewModel = await ready()
        ..pickQuickAmount(50);

      expect(viewModel.amount, Points.whole(50));
      expect(TradeSheetViewModel.quickAmounts, <int>[10, 50, 100, 500]);
    });

    test("estimates whole shares at the side's ask", () async {
      final viewModel = await ready()
        ..setAmountText('25');

      expect(viewModel.estimate?.contracts, 58);
      expect(viewModel.estimate?.cost, Points(2494));
      expect(viewModel.canConfirm, isTrue);

      viewModel.selectSide(MarketSide.no);
      expect(viewModel.estimate?.contracts, 42);
    });

    test('too little for one share blocks Confirm', () async {
      final viewModel = await ready();
      markets.onOrderbook = (_) => Ok<Orderbook>(book(yesAsk: Price(9900)));
      await viewModel.refreshAsk();

      viewModel.setAmountText('0');
      expect(viewModel.block, isNull, reason: 'nothing typed yet');
      // One point cannot buy a share at 0.99: 1.00 / 0.99 = 1. Two can.
      viewModel.setAmountText('1');
      expect(viewModel.estimate?.contracts, 1);
      markets.onOrderbook = (_) => Ok<Orderbook>(book(yesAsk: Price.one));
      await viewModel.refreshAsk();
      expect(viewModel.estimate?.contracts, 1);

      markets.onOrderbook = (_) => Ok<Orderbook>(book(yesAsk: Price.zero));
      await viewModel.refreshAsk();
      expect(viewModel.block, TradeBlock.tooSmall);
      expect(viewModel.canConfirm, isFalse);
    });

    test('more than the balance blocks Confirm', () async {
      trading.onPortfolio = () =>
          Ok<Portfolio>(samplePortfolio(balance: Points.whole(40)));
      final viewModel = await ready()
        ..setAmountText('41');

      expect(viewModel.block, TradeBlock.overBalance);
      expect(viewModel.canConfirm, isFalse);

      viewModel.setAmountText('40');
      expect(viewModel.block, isNull);
      expect(viewModel.canConfirm, isTrue);
    });

    test('without a balance yet, Confirm waits', () async {
      trading.onPortfolio = () => const Err<Portfolio>(NetworkFailure());
      final viewModel = await ready()
        ..setAmountText('25');

      expect(viewModel.balance.value, isNull);
      expect(viewModel.block, isNull);
      expect(viewModel.canConfirm, isFalse);
    });
  });

  test('a side without an ask says so and blocks Confirm', () async {
    markets.onOrderbook = (_) => Ok<Orderbook>(book(yesAsk: Price(4300)));
    final viewModel = await ready(side: MarketSide.no)
      ..setAmountText('25');

    expect(viewModel.ask, isNull);
    expect(viewModel.block, TradeBlock.noPrice);
    expect(viewModel.canConfirm, isFalse);

    viewModel.selectSide(MarketSide.yes);
    expect(viewModel.block, isNull);
  });

  test('a closed market blocks Confirm', () async {
    markets.onDetail = (_) =>
        Ok<MarketDetail>(detail(status: MarketStatus.closed));
    final viewModel = await ready()
      ..setAmountText('25');

    expect(viewModel.block, TradeBlock.marketClosed);
    expect(viewModel.canConfirm, isFalse);
    expect(TradeBlock.marketClosed.messageKey, 'trade_sheet.market_closed');
  });

  test('before the orderbook answers there is no ask and no block', () async {
    markets.holdOrderbook = true;
    final viewModel = await ready()
      ..setAmountText('25');

    expect(viewModel.askLoaded.value, isFalse);
    expect(viewModel.block, isNull);
    expect(viewModel.canConfirm, isFalse);
  });

  group('the ask', () {
    test('is read again every 15 s while open, and not after', () {
      fakeAsync((async) {
        final viewModel = make()..onReady();
        async.flushMicrotasks();
        expect(markets.orderbookCalls, hasLength(1));

        markets.onOrderbook = (_) =>
            Ok<Orderbook>(book(yesAsk: Price(4500), noAsk: Price(5700)));
        async.elapse(const Duration(seconds: 15));
        expect(markets.orderbookCalls, hasLength(2));
        expect(viewModel.ask, Price(4500));

        async.elapse(const Duration(seconds: 30));
        expect(markets.orderbookCalls, hasLength(4));

        viewModel.onClose();
        async.elapse(const Duration(minutes: 1));
        expect(markets.orderbookCalls, hasLength(4));
      });
    });

    test('a failed read keeps the last ask and marks it stale', () async {
      final viewModel = await ready();
      markets.onOrderbook = (_) => const Err<Orderbook>(NetworkFailure());

      await viewModel.refreshAsk();

      expect(viewModel.ask, Price(4300));
      expect(viewModel.askStale.value, isTrue);

      markets.onOrderbook = (_) => Ok<Orderbook>(book(yesAsk: Price(4400)));
      await viewModel.refreshAsk();
      expect(viewModel.askStale.value, isFalse);
      expect(viewModel.ask, Price(4400));
    });

    test('a late answer is dropped for a newer one', () async {
      markets.holdOrderbook = true;
      final viewModel = make()..onReady();
      await pumpEventQueue();
      final second = viewModel.refreshAsk();
      await pumpEventQueue();

      markets.heldOrderbooks[1].complete(
        Ok<Orderbook>(book(yesAsk: Price(4500))),
      );
      await second;
      markets.heldOrderbooks[0].complete(
        Ok<Orderbook>(book(yesAsk: Price(4100))),
      );
      await pumpEventQueue();

      expect(viewModel.ask, Price(4500));
    });
  });

  group('confirm', () {
    test('sends the order with one key and opens the result', () async {
      final viewModel = await ready(side: MarketSide.no)
        ..setAmountText('25');

      await viewModel.confirm();

      final call = trading.orderCalls.single;
      expect(call.request.ticker, ticker);
      expect(call.request.side, MarketSide.no);
      expect(call.request.amount, Points.whole(25));
      expect(call.idempotencyKey, 'key-1');
      expect(navigation.calls.single.method, 'offNamed');
      expect(navigation.calls.single.route, Routes.orderResult);
      expect(navigation.calls.single.arguments, isA<OrderFill>());
      expect(analytics.names.last, 'practice_order_placed');
      expect(analytics.events.last.parameters, <String, Object>{
        'ticker': ticker,
        'side': 'no',
      });
      expect(viewModel.submitting.value, isFalse);
    });

    test('a retry after a network failure reuses the key', () async {
      trading.onOrder = (_) => const Err<OrderFill>(NetworkFailure());
      final viewModel = await ready()
        ..setAmountText('25');

      await viewModel.confirm();
      expect(viewModel.orderError.value, isA<NetworkFailure>());
      await viewModel.confirm();

      expect(trading.orderCalls.map((call) => call.idempotencyKey), <String>[
        'key-1',
        'key-1',
      ]);
      expect(navigation.calls, isEmpty);
    });

    test('a changed amount or side starts a new intent', () async {
      trading.onOrder = (_) => const Err<OrderFill>(TimeoutFailure());
      final viewModel = await ready()
        ..setAmountText('25');

      await viewModel.confirm();
      viewModel.setAmountText('30');
      expect(viewModel.orderError.value, isNull);
      await viewModel.confirm();
      viewModel.selectSide(MarketSide.no);
      await viewModel.confirm();
      // Typing the same value again is no change.
      viewModel.setAmountText('30');
      await viewModel.confirm();

      expect(trading.orderCalls.map((call) => call.idempotencyKey), <String>[
        'key-1',
        'key-2',
        'key-3',
        'key-3',
      ]);
    });

    test('a success starts a new intent', () async {
      final viewModel = await ready()
        ..setAmountText('25');

      await viewModel.confirm();
      await viewModel.confirm();

      expect(trading.orderCalls.map((call) => call.idempotencyKey), <String>[
        'key-1',
        'key-2',
      ]);
    });

    test('a definite refusal starts a new intent', () async {
      trading.onOrder = (_) => const Err<OrderFill>(ValidationFailure());
      final viewModel = await ready()
        ..setAmountText('25');

      await viewModel.confirm();
      await viewModel.confirm();

      expect(trading.orderCalls.map((call) => call.idempotencyKey), <String>[
        'key-1',
        'key-2',
      ]);
    });

    test('insufficient balance shows its message and reloads it', () async {
      final viewModel = await ready()
        ..setAmountText('25');
      trading
        ..onOrder = ((_) =>
            const Err<OrderFill>(TradeRejectedFailure.insufficientBalance()))
        ..onPortfolio = () =>
            Ok<Portfolio>(samplePortfolio(balance: Points.whole(20)));

      await viewModel.confirm();
      await pumpEventQueue();

      expect(
        viewModel.orderError.value?.messageKey,
        'failure.insufficient_balance',
      );
      expect(trading.portfolioCalls, 2);
      expect(viewModel.balance.value, Points.whole(20));
      expect(viewModel.block, TradeBlock.overBalance);
    });

    test('no liquidity reloads the ask', () async {
      final viewModel = await ready()
        ..setAmountText('25');
      trading.onOrder = (_) =>
          const Err<OrderFill>(TradeRejectedFailure.noLiquidity());

      await viewModel.confirm();
      await pumpEventQueue();

      expect(markets.orderbookCalls, hasLength(2));
    });

    test('market closed reloads the market past the cache', () async {
      final viewModel = await ready()
        ..setAmountText('25');
      trading.onOrder = (_) =>
          const Err<OrderFill>(TradeRejectedFailure.marketClosed());
      markets.onDetail = (_) =>
          Ok<MarketDetail>(detail(status: MarketStatus.closed));

      await viewModel.confirm();
      await pumpEventQueue();

      expect(markets.detailCalls.last, (ticker, true));
      expect(viewModel.block, TradeBlock.marketClosed);
    });

    test(
      'while sending, nothing changes and a second tap is ignored',
      () async {
        trading.holdOrder = true;
        final viewModel = await ready()
          ..setAmountText('25');

        final sending = viewModel.confirm();
        await pumpEventQueue();
        expect(viewModel.submitting.value, isTrue);
        expect(viewModel.canConfirm, isFalse);

        await viewModel.confirm();
        viewModel
          ..setAmountText('99')
          ..selectSide(MarketSide.no);
        expect(trading.orderCalls, hasLength(1));
        expect(viewModel.amountText.value, '25');
        expect(viewModel.side.value, MarketSide.yes);

        trading.heldOrders.single.complete(
          Ok<OrderFill>(sampleFill(trading.orderCalls.single.request)),
        );
        await sending;
        expect(viewModel.submitting.value, isFalse);
      },
    );

    test('an answer after the sheet closed goes nowhere', () async {
      trading.holdOrder = true;
      final viewModel = await ready()
        ..setAmountText('25');

      final sending = viewModel.confirm();
      await pumpEventQueue();
      viewModel.onClose();
      trading.heldOrders.single.complete(
        Ok<OrderFill>(sampleFill(trading.orderCalls.single.request)),
      );
      await sending;

      expect(navigation.calls, isEmpty);
      expect(analytics.names, isNot(contains('practice_order_placed')));
    });

    test('does nothing when Confirm is off', () async {
      final viewModel = await ready();

      await viewModel.confirm();

      expect(trading.orderCalls, isEmpty);
    });
  });

  test('answers after the sheet closed are dropped', () async {
    markets
      ..holdDetail = true
      ..holdOrderbook = true;
    trading.holdPortfolio = true;
    final viewModel = make()..onReady();
    await pumpEventQueue();
    viewModel.onClose();

    markets.heldDetails.single.complete(Ok<MarketDetail>(detail()));
    markets.heldOrderbooks.single.complete(
      Ok<Orderbook>(book(yesAsk: Price(4300))),
    );
    trading.heldPortfolios.single.complete(Ok<Portfolio>(samplePortfolio()));
    await pumpEventQueue();

    expect(viewModel.market.value, isA<ViewLoading<MarketDetail>>());
    expect(viewModel.ask, isNull);
    expect(viewModel.balance.value, isNull);
    expect(analytics.events, isEmpty);
  });

  test('onReady after the sheet closed starts nothing', () {
    fakeAsync((async) {
      make()
        ..onClose()
        ..onReady();
      async.elapse(const Duration(minutes: 1));

      expect(markets.detailCalls, isEmpty);
      expect(markets.orderbookCalls, isEmpty);
      expect(async.periodicTimerCount, 0);
    });
  });
}

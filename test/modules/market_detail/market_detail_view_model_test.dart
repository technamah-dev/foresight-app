import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/services/analytics_service.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/candle.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/market_tick.dart';
import 'package:foresight/data/models/price.dart';
import 'package:foresight/data/realtime/realtime_service.dart';
import 'package:foresight/domain/real_money_gate.dart';
import 'package:foresight/modules/market_detail/market_detail_view_model.dart';
import 'package:foresight/modules/pro/paywall_source.dart';

import '../../helpers/fake_market_repository.dart';
import '../../helpers/fake_navigation_service.dart';
import '../../helpers/fake_realtime_service.dart';
import '../../helpers/fake_session_service.dart';
import '../../helpers/real_money_gate.dart';
import '../../helpers/recording_analytics_service.dart';

const ticker = 'SAMPLE-IDX-27JAN13';

MarketDetail detail({MarketStatus status = MarketStatus.open}) => MarketDetail(
  market: MarketSummary(
    ticker: ticker,
    eventTicker: 'SAMPLE-IDX-27JAN',
    seriesTicker: 'SAMPLE-IDX',
    title: 'Will the sample index close above 100?',
    eventTitle: 'Sample index in January',
    category: 'economy',
    status: status,
    volume24h: Quantity.whole(18300),
    closeTime: DateTime.utc(2027, 1, 13, 21),
    lastPrice: Price(4200),
    previousPrice: Price(3900),
    yesAsk: Price(4300),
    noAsk: Price(5800),
  ),
  rulesPrimary: 'Sample rules.',
  settlementSources: <SettlementSource>[
    SettlementSource(
      name: 'Sample source',
      url: Uri.parse('https://example.com/data'),
    ),
  ],
);

CandleSeries series(CandleRange range, List<int> percents) => CandleSeries(
  ticker: ticker,
  range: range,
  periodMinutes: 60,
  candles: <Candle>[
    for (final (index, percent) in percents.indexed)
      Candle(
        time: DateTime.utc(2027).add(Duration(hours: index)),
        priceClose: Price(percent * 100),
      ),
  ],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeMarketRepository markets;
  late FakeConfigRepository config;
  late FakeRealtimeService realtime;
  late FakeNavigationService navigation;
  late RecordingAnalyticsService analytics;

  MarketDetailViewModel make({
    String? id = ticker,
    bool isPro = false,
    FakeSessionService? session,
    RealMoneyGate? gate,
  }) => MarketDetailViewModel(
    ticker: id,
    markets: markets,
    config: config,
    session: session ?? FakeSessionService(isPro: isPro),
    realtime: realtime,
    navigation: navigation,
    analytics: analytics,
    gate: gate ?? realMoneyGate(flag: false),
  );

  MarketDetail shown(MarketDetailViewModel viewModel) =>
      (viewModel.state.value as ViewData<MarketDetail>).data;

  setUp(() {
    markets = FakeMarketRepository()
      ..onDetail = ((_) => Ok<MarketDetail>(detail()))
      ..onCandles = ((_, range) =>
          Ok<CandleSeries>(series(range, <int>[38, 43])));
    config = FakeConfigRepository(attributionText: 'Sample attribution.');
    realtime = FakeRealtimeService(status: RealtimeStatus.live);
    navigation = FakeNavigationService();
    analytics = RecordingAnalyticsService();
  });

  test(
    'covered by another page: listens to nothing, then refreshes once',
    () async {
      final viewModel = make()..onReady();
      addTearDown(viewModel.onClose);
      await pumpEventQueue();
      expect(realtime.listening, <String>{ticker});
      final reads = markets.detailCalls.length;

      viewModel.pauseUpdates();
      expect(realtime.listening, isEmpty);

      viewModel.resumeUpdates();
      await pumpEventQueue();
      expect(realtime.listening, <String>{ticker});
      expect(markets.detailCalls, hasLength(reads + 1));
      expect(markets.detailCalls.last, (ticker, true));
    },
  );

  test('covered before it loads: starts paused', () async {
    final viewModel = make()
      ..pauseUpdates()
      ..onReady();
    addTearDown(viewModel.onClose);
    await pumpEventQueue();
    expect(viewModel.state.value, isA<ViewData<MarketDetail>>());
    expect(realtime.listening, isEmpty);

    viewModel.resumeUpdates();
    await pumpEventQueue();
    expect(realtime.listening, <String>{ticker});
  });

  test('a ticker that is not one is "not found", with nothing sent', () async {
    final viewModel = make(id: null)..onReady();
    await pumpEventQueue();

    expect(
      viewModel.state.value,
      isA<ViewFailure<MarketDetail>>().having(
        (state) => state.failure,
        'failure',
        isA<NotFoundFailure>(),
      ),
    );
    expect(markets.detailCalls, isEmpty);
    expect(markets.candleCalls, isEmpty);
    expect(config.loads, 0);
    expect(realtime.listening, isEmpty);

    viewModel.buy(MarketSide.yes);
    await viewModel.openBrief();
    await viewModel.load();
    await viewModel.refreshAll();
    expect(navigation.calls, isEmpty);
    expect(markets.detailCalls, isEmpty);
    viewModel.onClose();
  });

  test('loads the market, the week chart and the attribution', () async {
    final viewModel = make();
    expect(viewModel.state.value, isA<ViewLoading<MarketDetail>>());
    viewModel.onReady();
    await pumpEventQueue();

    expect(markets.detailCalls, <(String, bool)>[(ticker, false)]);
    expect(markets.candleCalls, <(String, CandleRange, bool)>[
      (ticker, CandleRange.week, false),
    ]);
    expect(shown(viewModel).market.title, contains('sample index'));
    expect(viewModel.range.value, MarketDetailViewModel.defaultRange);
    expect(viewModel.chart.value, isA<ViewData<CandleSeries>>());
    expect(viewModel.attribution.value, 'Sample attribution.');
    expect(analytics.events, <Matcher>[
      isA<MarketViewed>().having((event) => event.ticker, 'ticker', ticker),
    ]);

    await viewModel.refreshAll();
    expect(analytics.events, hasLength(1));
    viewModel.onClose();
  });

  test('a failed load shows the error, and Retry loads again', () async {
    markets.onDetail = (_) => const Err<MarketDetail>(NetworkFailure());
    final viewModel = make()..onReady();
    await pumpEventQueue();
    expect(viewModel.state.value, isA<ViewFailure<MarketDetail>>());
    expect(analytics.events, isEmpty);

    markets.onDetail = (_) => Ok<MarketDetail>(detail());
    final retry = viewModel.load();
    expect(viewModel.state.value, isA<ViewLoading<MarketDetail>>());
    await retry;
    expect(viewModel.state.value, isA<ViewData<MarketDetail>>());
    viewModel.onClose();
  });

  test('a market the server does not know is "not found"', () async {
    markets.onDetail = (_) => const Err<MarketDetail>(NotFoundFailure());
    final viewModel = make()..onReady();
    await pumpEventQueue();

    expect(
      (viewModel.state.value as ViewFailure<MarketDetail>).failure,
      isA<NotFoundFailure>(),
    );
    viewModel.onClose();
  });

  test('pull to refresh skips the cache; a failure marks it stale', () async {
    final viewModel = make()..onReady();
    await pumpEventQueue();

    markets.onDetail = (_) => const Err<MarketDetail>(ServerFailure());
    await viewModel.refreshAll();
    expect(markets.detailCalls.last, (ticker, true));
    expect(markets.candleCalls.last, (ticker, CandleRange.week, true));
    expect(viewModel.state.value, isA<ViewData<MarketDetail>>());
    expect(viewModel.stale.value, isTrue);

    markets.onDetail = (_) => Ok<MarketDetail>(detail());
    await viewModel.refreshAll();
    expect(viewModel.stale.value, isFalse);
    viewModel.onClose();
  });

  group('chart', () {
    test('a new range loads its candles and is counted', () async {
      final viewModel = make()..onReady();
      await pumpEventQueue();

      viewModel
        ..selectRange(CandleRange.week)
        ..selectRange(CandleRange.month);
      expect(viewModel.chart.value, isA<ViewLoading<CandleSeries>>());
      await pumpEventQueue();

      expect(markets.candleCalls.map((call) => call.$2), <CandleRange>[
        CandleRange.week,
        CandleRange.month,
      ]);
      expect(
        (viewModel.chart.value as ViewData<CandleSeries>).data.range,
        CandleRange.month,
      );
      expect(
        analytics.events.whereType<ChartRangeSelected>().map(
          (event) => event.range,
        ),
        <String>['1M'],
      );
      viewModel.onClose();
    });

    test('an answer for a range already left is dropped', () async {
      final viewModel = make()..onReady();
      await pumpEventQueue();
      markets.holdCandles = true;

      viewModel
        ..selectRange(CandleRange.day)
        ..selectRange(CandleRange.all);
      await pumpEventQueue();
      markets.heldCandles[1].$2.complete(
        Ok<CandleSeries>(series(CandleRange.all, <int>[10, 20])),
      );
      await pumpEventQueue();
      markets.heldCandles[0].$2.complete(
        Ok<CandleSeries>(series(CandleRange.day, <int>[30, 40])),
      );
      await pumpEventQueue();

      expect(
        (viewModel.chart.value as ViewData<CandleSeries>).data.range,
        CandleRange.all,
      );
      viewModel.onClose();
    });

    test('a failed chart offers Retry and keeps the market', () async {
      markets.onCandles = (_, _) => const Err<CandleSeries>(NetworkFailure());
      final viewModel = make()..onReady();
      await pumpEventQueue();

      expect(viewModel.chart.value, isA<ViewFailure<CandleSeries>>());
      expect(viewModel.state.value, isA<ViewData<MarketDetail>>());

      markets.onCandles = (_, range) =>
          Ok<CandleSeries>(series(range, <int>[50, 51]));
      await viewModel.retryChart();
      expect(viewModel.chart.value, isA<ViewData<CandleSeries>>());
      viewModel.onClose();
    });
  });

  test('live ticks move the prices; closing stops listening', () async {
    final viewModel = make()..onReady();
    await pumpEventQueue();
    expect(realtime.listening, <String>{ticker});

    realtime.emit(
      MarketTick(ticker: ticker, lastPrice: Price(6100), yesBid: Price(6000)),
    );
    await pumpEventQueue();
    expect(shown(viewModel).market.chance, Price(6100));
    expect(shown(viewModel).market.noAsk, Price(4000));
    expect(shown(viewModel).rulesPrimary, 'Sample rules.');

    viewModel.onClose();
    await pumpEventQueue();
    expect(realtime.listening, isEmpty);
  });

  test('while the socket is not live, refreshes quietly every 15 s', () {
    fakeAsync((async) {
      realtime = FakeRealtimeService();
      final viewModel = make()..onReady();
      async.flushMicrotasks();
      expect(markets.detailCalls, hasLength(1));

      markets.onDetail = (_) => const Err<MarketDetail>(NetworkFailure());
      async.elapse(const Duration(seconds: 15));
      expect(markets.detailCalls.last, (ticker, true));
      expect(viewModel.state.value, isA<ViewData<MarketDetail>>());
      expect(viewModel.stale.value, isTrue);

      realtime.setStatus(RealtimeStatus.live);
      async.elapse(const Duration(minutes: 1));
      expect(markets.detailCalls, hasLength(2));
      viewModel.onClose();
    });
  });

  test('a late answer after closing is dropped', () async {
    final viewModel = make();
    final load = viewModel.load();
    viewModel.onClose();
    await load;

    expect(viewModel.state.value, isA<ViewLoading<MarketDetail>>());
    expect(analytics.events, isEmpty);
  });

  group('actions', () {
    test('buying opens the trade sheet for the side, while open', () async {
      final viewModel = make()..buy(MarketSide.yes);
      expect(navigation.calls, isEmpty);

      viewModel.onReady();
      await pumpEventQueue();
      viewModel
        ..buy(MarketSide.yes)
        ..buy(MarketSide.no);
      expect(navigation.calls, <NavigationCall>[
        (
          method: 'toNamed',
          route: Routes.tradeSheetOf(ticker),
          arguments: MarketSide.yes,
        ),
        (
          method: 'toNamed',
          route: Routes.tradeSheetOf(ticker),
          arguments: MarketSide.no,
        ),
      ]);
      viewModel.onClose();
    });

    test('a market that is not open cannot be bought', () async {
      markets.onDetail = (_) =>
          Ok<MarketDetail>(detail(status: MarketStatus.closed));
      final viewModel = make()..onReady();
      await pumpEventQueue();

      viewModel.buy(MarketSide.yes);
      expect(navigation.calls, isEmpty);
      viewModel.onClose();
    });

    test('Trade with real money shows only while real money is open, and '
        'opens the real-money order while the market is open', () async {
      expect(make().showsRealMoney, isFalse);
      final viewModel = make(gate: realMoneyGate())..tradeWithRealMoney();
      expect(viewModel.showsRealMoney, isTrue);
      expect(navigation.calls, isEmpty);

      viewModel.onReady();
      await pumpEventQueue();
      viewModel.tradeWithRealMoney();

      expect(navigation.calls, <NavigationCall>[
        (
          method: 'toNamed',
          route: Routes.realMoneyOrderOf(ticker),
          arguments: null,
        ),
      ]);
      viewModel.onClose();
    });

    test('no real-money order with real money closed, for a closed market or '
        'without a market', () async {
      final closedGate = make()..onReady();
      markets.onDetail = (_) =>
          Ok<MarketDetail>(detail(status: MarketStatus.closed));
      final closedMarket = make(gate: realMoneyGate())..onReady();
      final missing = make(id: null, gate: realMoneyGate())..onReady();
      await pumpEventQueue();

      closedGate.tradeWithRealMoney();
      closedMarket.tradeWithRealMoney();
      missing.tradeWithRealMoney();

      expect(navigation.calls, isEmpty);
      for (final viewModel in [closedGate, closedMarket, missing]) {
        viewModel.onClose();
      }
    });

    test("the bell opens this market's alerts; no market, no bell", () {
      final viewModel = make()..openAlerts();
      final missing = make(id: null)..openAlerts();

      expect(viewModel.hasMarket, isTrue);
      expect(missing.hasMarket, isFalse);
      expect(navigation.calls.single.route, Routes.marketAlertsOf(ticker));
    });

    test('Pro bought on the paywall shows on the brief card', () async {
      final session = FakeSessionService();
      navigation = _PaywallSellsPro(session);
      final viewModel = make(session: session);
      expect(viewModel.pro.value, isFalse);

      await viewModel.openBrief();

      expect(viewModel.pro.value, isTrue);
      expect(navigation.calls.single.route, Routes.pro);
    });

    test('closed while the paywall is open, it reads Pro no more', () async {
      final session = FakeSessionService();
      navigation = _PaywallSellsPro(session);
      final viewModel = make(session: session);
      expect(viewModel.pro.value, isFalse);

      final opening = viewModel.openBrief();
      viewModel.onClose();
      await opening;

      expect(viewModel.pro.value, isFalse);
    });

    test('the brief opens for Pro users, and Pro for the rest', () async {
      await make(isPro: true).openBrief();
      await make().openBrief();
      make().openMarkets();

      expect(navigation.calls, <NavigationCall>[
        (method: 'toNamed', route: Routes.aiBriefOf(ticker), arguments: null),
        (
          method: 'toNamed',
          route: Routes.pro,
          arguments: PaywallSource.briefTeaser,
        ),
        (method: 'backTo', route: Routes.markets, arguments: null),
        (method: 'offAllNamed', route: Routes.markets, arguments: null),
      ]);
    });

    test('Markets open below: back to it, nothing new', () {
      navigation.openRoutes.add(Routes.markets);
      make().openMarkets();

      expect(navigation.calls, <NavigationCall>[
        (method: 'backTo', route: Routes.markets, arguments: null),
      ]);
    });
  });
}

/// A paywall where the user buys Pro before it closes.
class _PaywallSellsPro extends FakeNavigationService {
  _PaywallSellsPro(this._session);

  final FakeSessionService _session;

  @override
  Future<Object?> toNamed(String route, {Object? arguments}) {
    if (route == Routes.pro) _session.isPro = true;
    return super.toNamed(route, arguments: arguments);
  }
}

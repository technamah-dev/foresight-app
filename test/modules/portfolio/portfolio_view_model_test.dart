import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/app/widgets/app_navigation_bar.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/points.dart';
import 'package:foresight/data/models/practice.dart';
import 'package:foresight/modules/portfolio/portfolio_view_model.dart';

import '../../helpers/app_lifecycle.dart';
import '../../helpers/fake_market_repository.dart';
import '../../helpers/fake_navigation_service.dart';
import '../../helpers/fake_trading_repository.dart';
import '../../helpers/recording_analytics_service.dart';
import '../market_detail/market_detail_view_model_test.dart'
    show detail, ticker;
import '../payout/payout_view_model_test.dart' show settled;
import '../position/position_view_model_test.dart' show position;

/// 10,000 points, one open position in [ticker] worth 43 points, one
/// settled position in another market, and a score from one forecast.
Portfolio portfolio({Points? balance}) => Portfolio(
  balance: balance ?? Points.whole(10000),
  openPositionsValue: Points.whole(43),
  forecastScore: ForecastScore(
    resolvedCount: 1,
    brier: Brier.parse('0.16', 'brier'),
  ),
  positions: <PracticePosition>[
    position(),
    samplePosition(
      ticker: 'SAMPLE-GDP-26Q3',
      status: PositionStatus.settled,
      result: MarketSide.yes,
    ),
  ],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeTradingRepository trading;
  late FakeMarketRepository markets;
  late FakeNavigationService navigation;
  late RecordingAnalyticsService analytics;

  PortfolioViewModel make() {
    final viewModel = PortfolioViewModel(
      trading: trading,
      markets: markets,
      navigation: navigation,
      analytics: analytics,
    );
    addTearDown(viewModel.onClose);
    return viewModel;
  }

  Future<PortfolioViewModel> ready() async {
    final viewModel = make()..onReady();
    await pumpEventQueue();
    return viewModel;
  }

  Portfolio? shown(PortfolioViewModel viewModel) =>
      switch (viewModel.state.value) {
        ViewData<Portfolio>(:final data) => data,
        _ => null,
      };

  setUp(() {
    trading = FakeTradingRepository()
      ..onPortfolio = (() => Ok<Portfolio>(portfolio()));
    markets = FakeMarketRepository()
      ..onDetail = ((_) => Ok<MarketDetail>(detail()));
    navigation = FakeNavigationService();
    analytics = RecordingAnalyticsService();
  });

  testWidgets('refresh pauses in the background and stops on close', (
    tester,
  ) async {
    final viewModel = make()..onReady();
    await expectForegroundRefresh(
      tester,
      reads: () => trading.portfolioCalls,
      close: viewModel.onClose,
    );
  });

  testWidgets('refresh pauses while another page covers it', (tester) async {
    await expectCoveredPause(
      tester,
      reads: () => trading.portfolioCalls,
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

  test('loads the portfolio and its titles, and tracks the view', () async {
    final viewModel = make()..onReady();
    expect(viewModel.state.value, isA<ViewLoading<Portfolio>>());
    await pumpEventQueue();

    expect(shown(viewModel)?.positions, hasLength(2));
    expect(viewModel.titles.of(ticker), detail().market.title);
    expect(markets.detailCalls.map((call) => call.$1), <String>[
      ticker,
      'SAMPLE-GDP-26Q3',
    ]);
    expect(analytics.names, <String>['portfolio_viewed']);

    await viewModel.reload();
    expect(analytics.names, <String>['portfolio_viewed']);
    expect(markets.detailCalls, hasLength(2));
  });

  test('a failed load shows the error, and Retry loads', () async {
    trading.onPortfolio = () => const Err<Portfolio>(NetworkFailure());
    final viewModel = await ready();
    expect(viewModel.state.value, isA<ViewFailure<Portfolio>>());
    expect(analytics.events, isEmpty);

    // Pull to refresh with nothing on screen changes nothing.
    await viewModel.reload();
    expect(viewModel.state.value, isA<ViewFailure<Portfolio>>());

    trading.onPortfolio = () => Ok<Portfolio>(portfolio());
    await viewModel.load();
    expect(shown(viewModel), isNotNull);
  });

  test('refreshes every 15 s; a failure keeps it and marks it stale', () {
    fakeAsync((async) {
      final viewModel = make()..onReady();
      async.flushMicrotasks();
      expect(trading.portfolioCalls, 1);

      trading.onPortfolio = () => const Err<Portfolio>(NetworkFailure());
      async.elapse(PortfolioViewModel.defaultRefreshInterval);
      expect(trading.portfolioCalls, 2);
      expect(viewModel.stale.value, isTrue);
      expect(shown(viewModel), isNotNull);

      trading.onPortfolio = () =>
          Ok<Portfolio>(portfolio(balance: Points.whole(9000)));
      async.elapse(PortfolioViewModel.defaultRefreshInterval);
      expect(viewModel.stale.value, isFalse);
      expect(shown(viewModel)?.balance, Points.whole(9000));

      viewModel.onClose();
      async.elapse(const Duration(minutes: 1));
      expect(trading.portfolioCalls, 3);
    });
  });

  test('no refresh while there is nothing on screen', () {
    fakeAsync((async) {
      trading.onPortfolio = () => const Err<Portfolio>(NetworkFailure());
      make().onReady();
      async.elapse(const Duration(minutes: 1));

      expect(trading.portfolioCalls, 1);
    });
  });

  test('an answer after a newer one, or after close, is dropped', () async {
    trading.holdPortfolio = true;
    final viewModel = make()..onReady();
    await pumpEventQueue();
    final retry = viewModel.reload();
    await pumpEventQueue();
    trading.heldPortfolios[1].complete(
      Ok<Portfolio>(portfolio(balance: Points.whole(9000))),
    );
    await retry;
    trading.heldPortfolios[0].complete(Ok<Portfolio>(portfolio()));
    await pumpEventQueue();
    expect(shown(viewModel)?.balance, Points.whole(9000));

    final closing = viewModel.reload();
    await pumpEventQueue();
    viewModel.onClose();
    trading.heldPortfolios[2].complete(const Err<Portfolio>(NetworkFailure()));
    await closing;
    expect(viewModel.stale.value, isFalse);
  });

  test('onReady after the page closed starts nothing', () {
    fakeAsync((async) {
      make()
        ..onClose()
        ..onReady();
      async.elapse(const Duration(minutes: 1));

      expect(trading.portfolioCalls, 0);
      expect(async.periodicTimerCount, 0);
    });
  });

  test('switches between the open and settled positions', () async {
    final viewModel = await ready();
    expect(viewModel.tab.value, PositionsTab.open);

    viewModel.showTab(PositionsTab.settled);
    expect(viewModel.tab.value, PositionsTab.settled);
    viewModel.showTab(PositionsTab.settled);
    expect(viewModel.tab.value, PositionsTab.settled);
  });

  test('a position opens its page, a settled one its payout; back, the '
      'portfolio is read again', () async {
    final viewModel = await ready();
    await viewModel.openPosition(position());
    await viewModel.openPosition(settled());

    expect(navigation.calls, <NavigationCall>[
      (method: 'toNamed', route: Routes.positionOf(ticker), arguments: null),
      (method: 'toNamed', route: Routes.payoutOf(ticker), arguments: null),
    ]);
    expect(trading.portfolioCalls, 3);

    final opening = viewModel.openPosition(position());
    viewModel.onClose();
    await opening;
    expect(trading.portfolioCalls, 3);
  });

  test('Activity, the tabs and Browse markets', () async {
    final viewModel = await ready();
    viewModel
      ..openActivity()
      ..openInvite()
      ..selectTab(AppTab.home)
      ..browseMarkets();

    expect(navigation.calls, <NavigationCall>[
      (method: 'toNamed', route: Routes.activity, arguments: null),
      (method: 'toNamed', route: Routes.referral, arguments: null),
      (method: 'offAllNamed', route: Routes.home, arguments: null),
      (method: 'offAllNamed', route: Routes.markets, arguments: null),
    ]);
  });

  test('titles still on their way when the page closes are dropped', () async {
    markets.holdDetail = true;
    final viewModel = await ready();
    viewModel.onClose();
    for (final held in markets.heldDetails) {
      held.complete(Ok<MarketDetail>(detail()));
    }
    await pumpEventQueue();

    expect(viewModel.titles.of(ticker), ticker);
  });
}

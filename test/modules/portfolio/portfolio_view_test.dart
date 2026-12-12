import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/app/widgets/stale_data_banner.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/services/analytics_service.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/points.dart';
import 'package:foresight/data/models/practice.dart';
import 'package:foresight/data/repositories/market_repository.dart';
import 'package:foresight/data/repositories/trading_repository.dart';
import 'package:foresight/modules/portfolio/portfolio_binding.dart';
import 'package:foresight/modules/portfolio/portfolio_view.dart';
import 'package:foresight/modules/portfolio/portfolio_view_model.dart';
import 'package:get/get.dart';

import '../../helpers/fake_market_repository.dart';
import '../../helpers/fake_navigation_service.dart';
import '../../helpers/fake_trading_repository.dart';
import '../../helpers/recording_analytics_service.dart';
import '../../helpers/screen_harness.dart';
import '../market_detail/market_detail_view_model_test.dart'
    show detail, ticker;
import 'portfolio_view_model_test.dart' show portfolio;

void main() {
  late FakeTradingRepository trading;
  late FakeMarketRepository markets;
  late FakeNavigationService navigation;

  setUp(() {
    trading = FakeTradingRepository()
      ..onPortfolio = (() => Ok<Portfolio>(portfolio()));
    markets = FakeMarketRepository()
      ..onDetail = ((_) => Ok<MarketDetail>(detail()));
    navigation = FakeNavigationService();
  });

  tearDown(Get.reset);

  /// Closes the page's view model before the test ends: its refresh timer
  /// would otherwise outlive the widget tree.
  void pageTest(String description, WidgetTesterCallback body) =>
      testWidgets(description, (tester) async {
        await body(tester);
        if (Get.isRegistered<PortfolioViewModel>()) {
          Get.find<PortfolioViewModel>().onClose();
        }
      });

  Future<PortfolioViewModel> open(
    WidgetTester tester, {
    double textScale = 1,
  }) async {
    final viewModel = Get.put<PortfolioViewModel>(
      PortfolioViewModel(
        trading: trading,
        markets: markets,
        navigation: navigation,
        analytics: RecordingAnalyticsService(),
      ),
    );
    await pumpScreen(tester, const PortfolioView(), textScale: textScale);
    await tester.pump();
    return viewModel;
  }

  Finder list() => find
      .descendant(of: find.byType(ListView), matching: find.byType(Scrollable))
      .first;

  Future<void> reveal(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(finder, 120, scrollable: list());
    await tester.pump();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await reveal(tester, finder);
    await tester.tap(finder);
    await tester.pump();
  }

  Portfolio withScore(ForecastScore score, {bool positions = true}) =>
      Portfolio(
        balance: Points.whole(10000),
        openPositionsValue: Points.whole(43),
        forecastScore: score,
        positions: positions
            ? portfolio().positions
            : const <PracticePosition>[],
      );

  for (final scale in <double>[1, 2]) {
    pageTest('the portfolio at ${scale}x text', (tester) async {
      await open(tester, textScale: scale);

      for (final text in <String>[
        'Practice balance',
        '10,000 points',
        'Open positions value',
        'Forecast score',
        '0.16',
        'Lower is better. Based on 1 resolved forecast.',
        'Activity',
        'Open',
        'Settled',
        'Will the sample index close above 100?',
        'Yes · 100 shares',
        '▲ 1 point',
      ]) {
        await reveal(tester, find.text(text));
        expect(find.text(text), findsOneWidget, reason: text);
      }
      expect(find.text('Resolved Yes'), findsNothing);

      await tap(tester, find.text('Settled'));
      for (final text in <String>['Resolved Yes', '▲ 58 points']) {
        await reveal(tester, find.text(text));
        expect(find.text(text), findsOneWidget, reason: text);
      }
      expect(find.text('▲ 1 point'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  pageTest('meets the guidelines; rows and tiles read out as one', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await open(tester);

    expect(
      find.bySemanticsLabel('Open positions value\n43 points'),
      findsOneWidget,
    );
    await reveal(tester, find.text('Yes · 100 shares'));
    expect(
      tester.getSemantics(find.text('Yes · 100 shares')),
      isSemantics(
        label:
            'Will the sample index close above 100?\nYes · 100 shares\n'
            '43 points\nUp 1 point',
        isButton: true,
        hasTapAction: true,
      ),
    );
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    handle.dispose();
  });

  pageTest('no score yet: a dash, read out in words', (tester) async {
    final handle = tester.ensureSemantics();
    trading.onPortfolio = () =>
        Ok<Portfolio>(withScore(const ForecastScore(resolvedCount: 0)));
    await open(tester);

    expect(find.text('—'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Forecast score\nNo score yet'),
      findsOneWidget,
    );
    expect(
      find.text('Your score shows once one of your forecasts resolves.'),
      findsOneWidget,
    );
    handle.dispose();
  });

  pageTest('a score from several forecasts', (tester) async {
    trading.onPortfolio = () => Ok<Portfolio>(
      withScore(
        ForecastScore(resolvedCount: 3, brier: Brier.parse('0.2', 'brier')),
      ),
    );
    await open(tester);

    expect(find.text('0.20'), findsOneWidget);
    expect(
      find.text('Lower is better. Based on 3 resolved forecasts.'),
      findsOneWidget,
    );
  });

  pageTest('empty lists say so and lead to Markets', (tester) async {
    trading.onPortfolio = () => Ok<Portfolio>(
      withScore(const ForecastScore(resolvedCount: 0), positions: false),
    );
    await open(tester, textScale: 2);

    await reveal(tester, find.text('You have no open positions.'));
    await tap(tester, find.text('Browse markets'));
    expect(navigation.calls.single, (
      method: 'offAllNamed',
      route: Routes.markets,
      arguments: null,
    ));

    await tap(tester, find.text('Settled'));
    await reveal(
      tester,
      find.text('Positions show here once their markets resolve.'),
    );
    expect(tester.takeException(), isNull);
  });

  pageTest('a tile opens its position, a settled one its payout', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, find.text('Yes · 100 shares'));
    await tap(tester, find.text('Settled'));
    await tap(tester, find.text('Resolved Yes'));

    expect(navigation.calls.map((call) => call.route), <String>[
      Routes.positionOf(ticker),
      Routes.payoutOf('SAMPLE-GDP-26Q3'),
    ]);
  });

  pageTest('Activity, Invite friends, and the bottom bar switches tabs', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, find.text('Activity'));
    await tap(tester, find.text('Invite friends'));
    await tester.tap(find.text('Home'));
    await tester.pump();

    expect(navigation.calls, <NavigationCall>[
      (method: 'toNamed', route: Routes.activity, arguments: null),
      (method: 'toNamed', route: Routes.referral, arguments: null),
      (method: 'offAllNamed', route: Routes.home, arguments: null),
    ]);
  });

  pageTest('a failed refresh shows the stale banner; Retry reads again', (
    tester,
  ) async {
    final viewModel = await open(tester);
    trading.onPortfolio = () => const Err<Portfolio>(NetworkFailure());
    await viewModel.reload();
    await tester.pump();

    expect(find.byType(StaleDataBanner), findsOneWidget);
    trading.onPortfolio = () => Ok<Portfolio>(portfolio());
    await tester.tap(find.text('Try again'));
    await tester.pump();

    expect(find.byType(StaleDataBanner), findsNothing);
  });

  pageTest('pull to refresh reads the portfolio again', (tester) async {
    await open(tester);
    await tester.fling(list(), const Offset(0, 300), 1000);
    await tester.pumpAndSettle();

    expect(trading.portfolioCalls, 2);
  });

  pageTest('a failed load shows the error, and Retry loads', (tester) async {
    trading.onPortfolio = () => const Err<Portfolio>(NetworkFailure());
    await open(tester);

    trading.onPortfolio = () => Ok<Portfolio>(portfolio());
    await tester.tap(find.text('Try again'));
    await tester.pump();

    expect(find.text('Practice balance'), findsOneWidget);
  });

  pageTest('a spinner while loading', (tester) async {
    trading.holdPortfolio = true;
    await open(tester);

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  pageTest('PortfolioBinding registers the view model', (tester) async {
    Get
      ..put<TradingRepository>(trading)
      ..put<MarketRepository>(markets)
      ..put<NavigationService>(navigation)
      ..put<AnalyticsService>(RecordingAnalyticsService());
    PortfolioBinding().dependencies();

    expect(Get.find<PortfolioViewModel>().tab.value, PositionsTab.open);
  });
}

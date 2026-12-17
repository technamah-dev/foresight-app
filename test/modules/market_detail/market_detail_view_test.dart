import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/formatters.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/app/widgets/practice_disclaimer.dart';
import 'package:foresight/app/widgets/probability_chart.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/models/candle.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/market_tick.dart';
import 'package:foresight/data/models/price.dart';
import 'package:foresight/data/realtime/realtime_service.dart';
import 'package:foresight/domain/real_money_gate.dart';
import 'package:foresight/modules/market_detail/market_detail_view.dart';
import 'package:foresight/modules/market_detail/market_detail_view_model.dart';
import 'package:foresight/modules/pro/paywall_source.dart';
import 'package:get/get.dart';

import '../../helpers/fake_market_repository.dart';
import '../../helpers/fake_navigation_service.dart';
import '../../helpers/fake_realtime_service.dart';
import '../../helpers/fake_session_service.dart';
import '../../helpers/real_money_gate.dart';
import '../../helpers/recording_analytics_service.dart';
import '../../helpers/screen_harness.dart';
import 'market_detail_view_model_test.dart' show detail, series, ticker;

void main() {
  late FakeMarketRepository markets;
  late FakeRealtimeService realtime;
  late FakeNavigationService navigation;

  setUp(() {
    markets = FakeMarketRepository()
      ..onDetail = ((_) => Ok<MarketDetail>(detail()))
      ..onCandles = ((_, range) =>
          Ok<CandleSeries>(series(range, <int>[38, 40, 43])));
    realtime = FakeRealtimeService(status: RealtimeStatus.live);
    navigation = FakeNavigationService();
  });

  tearDown(Get.reset);

  Future<MarketDetailViewModel> open(
    WidgetTester tester, {
    double textScale = 1,
    String? id = ticker,
    bool isPro = false,
    RealMoneyGate? gate,
  }) async {
    final viewModel = Get.put<MarketDetailViewModel>(
      MarketDetailViewModel(
        ticker: id,
        markets: markets,
        config: FakeConfigRepository(attributionText: 'Sample attribution.'),
        session: FakeSessionService(isPro: isPro),
        realtime: realtime,
        navigation: navigation,
        analytics: RecordingAnalyticsService(),
        gate: gate ?? realMoneyGate(flag: false),
      ),
    );
    await pumpScreen(tester, const MarketDetailView(), textScale: textScale);
    await tester.pump();
    return viewModel;
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pump();
    await tester.tap(finder);
    await tester.pump();
  }

  /// Scrolls down until [finder] is on screen: at 200% text most of the
  /// page starts below the fold, where the list has not built it yet. The
  /// pump lays the list out where the scroll ended, so the next finder
  /// sees what is on screen now.
  Future<void> reveal(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(
      finder,
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump();
  }

  FilledButton buyButton(WidgetTester tester, String label) =>
      tester.widget<FilledButton>(find.widgetWithText(FilledButton, label));

  Future<void> scrollToEnd(WidgetTester tester) => tester.scrollUntilVisible(
    find.byType(PracticeDisclaimer),
    300,
    scrollable: find.byType(Scrollable).first,
  );

  for (final scale in <double>[1, 2]) {
    testWidgets('the market, chart, rules and sources at ${scale}x text', (
      tester,
    ) async {
      await open(tester, textScale: scale);

      expect(
        find.text('Will the sample index close above 100?'),
        findsOneWidget,
      );
      expect(find.text('Sample index in January'), findsOneWidget);
      expect(buyButton(tester, 'Buy Yes').onPressed, isNotNull);
      expect(buyButton(tester, 'Buy No').onPressed, isNotNull);

      final chart = find.bySemanticsLabel(
        'Chance over the last week: 38% to 43%',
      );
      for (final finder in <Finder>[
        find.text('42% chance'),
        find.text('▲ 3'),
        find.text('1W'),
        chart,
        find.text('Yes 43'),
        find.text('No 58'),
        find.text('18.3K traded'),
        find.text(
          'Closes ${Formatters.dateTime(DateTime.utc(2027, 1, 13, 21))}',
        ),
        find.text('Unlock with Pro'),
        find.text('Sample rules.'),
        find.text('Sample source'),
        find.text('example.com'),
        find.text('Sample attribution.'),
      ]) {
        await reveal(tester, finder);
        expect(finder, findsOneWidget);
      }
      await scrollToEnd(tester);
    });

    testWidgets('a closed market at ${scale}x text cannot be bought', (
      tester,
    ) async {
      markets.onDetail = (_) =>
          Ok<MarketDetail>(detail(status: MarketStatus.closed));
      await open(tester, textScale: scale);

      expect(find.text('Closed'), findsOneWidget);
      expect(find.text('This market is not open for trading.'), findsOneWidget);
      expect(buyButton(tester, 'Buy Yes').onPressed, isNull);
      expect(buyButton(tester, 'Buy No').onPressed, isNull);
    });

    testWidgets('a ticker that is not one at ${scale}x text', (tester) async {
      await open(tester, textScale: scale, id: null);

      expect(find.text('Market not found'), findsOneWidget);
      expect(find.byType(FilledButton), findsNothing);
      await tap(tester, find.text('Browse markets'));
      expect(navigation.calls, <NavigationCall>[
        (method: 'backTo', route: Routes.markets, arguments: null),
        (method: 'offAllNamed', route: Routes.markets, arguments: null),
      ]);
      expect(markets.detailCalls, isEmpty);
    });

    testWidgets('a failed load at ${scale}x text, and Retry', (tester) async {
      markets.onDetail = (_) => const Err<MarketDetail>(NetworkFailure());
      await open(tester, textScale: scale);

      expect(find.text(const NetworkFailure().messageKey.tr), findsOneWidget);
      markets.onDetail = (_) => Ok<MarketDetail>(detail());
      await tap(tester, find.text('Try again'));
      await tester.pump();
      await reveal(tester, find.text('42% chance'));
      expect(find.text('42% chance'), findsOneWidget);
    });

    testWidgets('stale prices at ${scale}x text, and Retry', (tester) async {
      final viewModel = await open(tester, textScale: scale);
      markets.onDetail = (_) => const Err<MarketDetail>(ServerFailure());
      await viewModel.refreshAll();
      await tester.pump();

      expect(find.text('Prices may be out of date.'), findsOneWidget);
      markets.onDetail = (_) => Ok<MarketDetail>(detail());
      await tap(tester, find.text('Try again'));
      await tester.pump();
      expect(find.text('Prices may be out of date.'), findsNothing);
    });

    testWidgets('a failed chart at ${scale}x text, and Retry', (tester) async {
      markets.onCandles = (_, _) => const Err<CandleSeries>(NetworkFailure());
      await open(tester, textScale: scale);

      await reveal(tester, find.text("Couldn't load the chart."));
      expect(find.text("Couldn't load the chart."), findsOneWidget);
      markets.onCandles = (_, range) =>
          Ok<CandleSeries>(series(range, <int>[38, 43]));
      await tap(tester, find.text('Try again'));
      await tester.pump();
      expect(find.byType(ProbabilityChart), findsOneWidget);
    });
  }

  testWidgets('meets the tap target, label and contrast guidelines', (
    tester,
  ) async {
    await open(tester);

    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    for (final finder in <Finder>[
      find.text('Unlock with Pro'),
      find.text('Sample attribution.'),
    ]) {
      await reveal(tester, finder);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
    }
  });

  testWidgets('a closed market meets the tap target guidelines', (
    tester,
  ) async {
    markets.onDetail = (_) =>
        Ok<MarketDetail>(detail(status: MarketStatus.closed));
    await open(tester);

    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  });

  testWidgets('shows a spinner while the market loads', (tester) async {
    markets.holdDetail = true;
    await open(tester);

    expect(find.bySemanticsLabel('Loading'), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);

    markets.heldDetails.single.complete(Ok<MarketDetail>(detail()));
    await tester.pump();
    expect(find.text('42% chance'), findsOneWidget);
  });

  testWidgets('the chart shows a spinner while its range loads', (
    tester,
  ) async {
    markets.holdCandles = true;
    await open(tester);

    expect(find.text('42% chance'), findsOneWidget);
    expect(find.bySemanticsLabel('Loading'), findsOneWidget);
    expect(find.byType(ProbabilityChart), findsNothing);
  });

  testWidgets('a range tab loads that range', (tester) async {
    await open(tester);
    await tap(tester, find.text('1M'));
    await tester.pump();

    expect(markets.candleCalls.last.$2, CandleRange.month);
    expect(
      find.bySemanticsLabel('Chance over the last month: 38% to 43%'),
      findsOneWidget,
    );
  });

  testWidgets('with real money closed, no Trade with real money', (
    tester,
  ) async {
    await open(tester);

    expect(find.text('Buy Yes'), findsOneWidget);
    expect(find.text('Trade with real money'), findsNothing);
  });

  testWidgets('with real money open, Trade with real money opens the '
      'real-money order', (tester) async {
    await open(tester, gate: realMoneyGate());

    await tester.tap(find.text('Trade with real money'));

    expect(navigation.calls.single.route, Routes.realMoneyOrderOf(ticker));
  });

  testWidgets('Buy Yes and Buy No open the trade sheet', (tester) async {
    await open(tester);
    await tester.tap(find.text('Buy Yes'));
    await tester.tap(find.text('Buy No'));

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
  });

  testWidgets("the bell opens the market's alerts", (tester) async {
    await open(tester);
    await tap(tester, find.byTooltip('Alerts for this market'));

    expect(navigation.calls, <NavigationCall>[
      (
        method: 'toNamed',
        route: Routes.marketAlertsOf(ticker),
        arguments: null,
      ),
    ]);
  });

  testWidgets('the AI brief teaser opens Pro for users without it', (
    tester,
  ) async {
    await open(tester);
    await reveal(tester, find.text('Unlock with Pro'));
    await tap(tester, find.text('Unlock with Pro'));

    expect(navigation.calls, <NavigationCall>[
      (
        method: 'toNamed',
        route: Routes.pro,
        arguments: PaywallSource.briefTeaser,
      ),
    ]);
  });

  testWidgets('Pro users open the AI brief', (tester) async {
    await open(tester, isPro: true);
    await reveal(tester, find.text('Read the brief'));
    await tap(tester, find.text('Read the brief'));

    expect(navigation.calls, <NavigationCall>[
      (method: 'toNamed', route: Routes.aiBriefOf(ticker), arguments: null),
    ]);
  });

  testWidgets('live prices move the chance and the pills', (tester) async {
    await open(tester);
    realtime.emit(
      MarketTick(ticker: ticker, lastPrice: Price(6100), yesAsk: Price(6200)),
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('61% chance'), findsOneWidget);
    await reveal(tester, find.text('Yes 62'));
    expect(find.text('Yes 62'), findsOneWidget);
  });

  testWidgets('pull to refresh skips the cache', (tester) async {
    await open(tester);

    await tester.fling(
      find.text('Will the sample index close above 100?'),
      const Offset(0, 400),
      1000,
    );
    await tester.pumpAndSettle();

    expect(markets.detailCalls.last, (ticker, true));
    expect(markets.candleCalls.last, (ticker, CandleRange.week, true));
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/app/widgets/app_navigation_bar.dart';
import 'package:foresight/app/widgets/market_card.dart';
import 'package:foresight/app/widgets/practice_disclaimer.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/market_page.dart';
import 'package:foresight/data/models/market_tick.dart';
import 'package:foresight/data/models/price.dart';
import 'package:foresight/data/realtime/realtime_service.dart';
import 'package:foresight/modules/home/home_view.dart';
import 'package:foresight/modules/home/home_view_model.dart';
import 'package:get/get.dart';

import '../../helpers/fake_market_repository.dart';
import '../../helpers/fake_navigation_service.dart';
import '../../helpers/fake_realtime_service.dart';
import '../../helpers/fake_session_service.dart';
import '../../helpers/recording_analytics_service.dart';
import '../../helpers/screen_harness.dart';

MarketSummary market(String ticker, int volume) => MarketSummary(
  ticker: ticker,
  eventTicker: 'SAMPLE',
  seriesTicker: 'SAMPLE',
  title: 'Sample market $ticker',
  category: 'crypto',
  status: MarketStatus.open,
  volume24h: Quantity.whole(volume),
  lastPrice: Price(4200),
  yesAsk: Price(4300),
  noAsk: Price(5800),
);

Result<MarketPage> page(List<MarketSummary> markets) =>
    Ok<MarketPage>(MarketPage(markets: markets));

void main() {
  late FakeMarketRepository markets;
  late FakeRealtimeService realtime;
  late FakeNavigationService navigation;

  final three = <MarketSummary>[
    market('M1', 10),
    market('M2', 30),
    market('M3', 20),
  ];

  setUp(() {
    markets = FakeMarketRepository(onList: (_) => page(three));
    realtime = FakeRealtimeService(status: RealtimeStatus.live);
    navigation = FakeNavigationService();
  });

  tearDown(Get.reset);

  Future<HomeViewModel> open(
    WidgetTester tester, {
    double textScale = 1,
    bool isPro = false,
  }) async {
    final viewModel = Get.put<HomeViewModel>(
      HomeViewModel(
        markets: markets,
        config: FakeConfigRepository(attributionText: 'Sample attribution.'),
        session: FakeSessionService(isPro: isPro),
        realtime: realtime,
        navigation: navigation,
        analytics: RecordingAnalyticsService(),
      ),
    );
    await pumpScreen(tester, const HomeView(), textScale: textScale);
    await tester.pump();
    return viewModel;
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pump();
    await tester.tap(finder);
    await tester.pump();
  }

  for (final scale in <double>[1, 2]) {
    testWidgets('featured, trending, Pro and the notes at ${scale}x text', (
      tester,
    ) async {
      await open(tester, textScale: scale);
      await expectAccessibleScreen(tester);

      expect(find.text('Featured'), findsOneWidget);
      expect(find.text('Sample market M2'), findsOneWidget);
      final cards = tester.widgetList<MarketCard>(find.byType(MarketCard));
      expect(cards.map((card) => card.market.ticker), <String>[
        'M2',
        'M3',
        'M1',
      ]);
      expect(cards.first.featured, isTrue);
      await tester.scrollUntilVisible(
        find.byType(PracticeDisclaimer),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Trending'), findsOneWidget);
      expect(find.text('See Pro'), findsOneWidget);
      await expectAccessibleScreen(tester);
      expect(find.text('Sample attribution.'), findsOneWidget);
      expect(find.byType(AppNavigationBar), findsOneWidget);
    });

    testWidgets('no open market at ${scale}x text, and Retry', (tester) async {
      markets.onList = (_) => page(const <MarketSummary>[]);
      await open(tester, textScale: scale);

      expect(
        find.text('No markets are open right now. Check back soon.'),
        findsOneWidget,
      );
      await tap(tester, find.text('Try again'));
      expect(markets.listCalls, hasLength(2));
      expect(markets.listCalls.last.refresh, isTrue);
    });

    testWidgets('a failed load at ${scale}x text, and Retry', (tester) async {
      markets.onList = (_) => const Err<MarketPage>(NetworkFailure());
      await open(tester, textScale: scale);

      expect(find.text(const NetworkFailure().messageKey.tr), findsOneWidget);
      markets.onList = (_) => page(three);
      await tap(tester, find.text('Try again'));
      await tester.pump();
      expect(find.text('Featured'), findsOneWidget);
    });

    testWidgets('stale prices at ${scale}x text, and Retry', (tester) async {
      final viewModel = await open(tester, textScale: scale);
      markets.onList = (_) => const Err<MarketPage>(ServerFailure());
      await viewModel.load(refresh: true);
      await tester.pump();

      expect(find.text('Prices may be out of date.'), findsOneWidget);
      markets.onList = (_) => page(three);
      await tap(tester, find.text('Try again'));
      await tester.pump();
      expect(find.text('Prices may be out of date.'), findsNothing);
    });
  }

  testWidgets('the credit and the Pro banner are not read as part of the '
      'featured card', (tester) async {
    final handle = tester.ensureSemantics();
    await open(tester);
    await tester.scrollUntilVisible(
      find.byType(PracticeDisclaimer),
      200,
      scrollable: find.byType(Scrollable).first,
    );

    final credit = tester.getSemantics(find.text('Sample attribution.'));
    expect(credit.label, 'Sample attribution.');
    final banner = tester.getSemantics(find.text('Foresight Pro'));
    expect(banner.label, isNot(contains('Sample market M2')));
    expect(banner.label, isNot(contains('Sample attribution.')));
    handle.dispose();
  });

  testWidgets('shows a spinner while loading', (tester) async {
    markets.hold = true;
    await open(tester);

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.bySemanticsLabel('Loading'), findsOneWidget);
  });

  testWidgets('opens a category, the markets, Pro and a tab', (tester) async {
    await open(tester);

    await tap(tester, find.widgetWithText(ChoiceChip, 'Crypto'));
    await tap(tester, find.text('Sample market M2'));
    await tap(tester, find.text('Sample market M1', skipOffstage: false));
    await tap(tester, find.text('See Pro', skipOffstage: false));
    await tap(tester, find.text('Markets'));

    expect(navigation.calls, <NavigationCall>[
      (
        method: 'offAllNamed',
        route: Routes.markets,
        arguments: MarketCategory.crypto,
      ),
      (method: 'toNamed', route: Routes.marketDetailOf('M2'), arguments: null),
      (method: 'toNamed', route: Routes.marketDetailOf('M1'), arguments: null),
      (method: 'toNamed', route: Routes.pro, arguments: null),
      (method: 'offAllNamed', route: Routes.markets, arguments: null),
    ]);
  });

  testWidgets('Pro users see no Pro banner', (tester) async {
    await open(tester, isPro: true);
    await tester.scrollUntilVisible(
      find.byType(PracticeDisclaimer),
      200,
      scrollable: find.byType(Scrollable).first,
    );

    expect(find.text('See Pro'), findsNothing);
  });

  testWidgets('live prices update the cards', (tester) async {
    await open(tester);
    expect(find.text('42% chance'), findsNWidgets(3));

    realtime.emit(MarketTick(ticker: 'M2', lastPrice: Price(7300)));
    await tester.pump();
    await tester.pump();

    expect(find.text('73% chance'), findsOneWidget);
    expect(find.text('42% chance'), findsNWidgets(2));
  });

  testWidgets('pull to refresh skips the cache', (tester) async {
    await open(tester);

    await tester.fling(find.byType(ListView), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();

    expect(markets.listCalls, hasLength(2));
    expect(markets.listCalls.last.refresh, isTrue);
  });
}

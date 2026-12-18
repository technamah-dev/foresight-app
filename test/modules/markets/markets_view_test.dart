import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/app/widgets/app_navigation_bar.dart';
import 'package:foresight/core/config/feature_flags.dart';
import 'package:foresight/core/config/flavor.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/market_page.dart';
import 'package:foresight/data/models/market_query.dart';
import 'package:foresight/modules/markets/markets_view.dart';
import 'package:foresight/modules/markets/markets_view_model.dart';
import 'package:get/get.dart';

import '../../helpers/fake_market_repository.dart';
import '../../helpers/fake_navigation_service.dart';
import '../../helpers/recording_analytics_service.dart';
import '../../helpers/screen_harness.dart';

MarketSummary market(String ticker) => MarketSummary(
  ticker: ticker,
  eventTicker: 'SAMPLE',
  seriesTicker: 'SAMPLE',
  title: 'Sample market $ticker',
  category: 'weather',
  status: MarketStatus.open,
);

Result<MarketPage> page(List<String> tickers, {String? next}) => Ok<MarketPage>(
  MarketPage(
    markets: <MarketSummary>[for (final ticker in tickers) market(ticker)],
    nextCursor: next,
  ),
);

void main() {
  late FakeMarketRepository markets;
  late FakeNavigationService navigation;

  setUp(() {
    markets = FakeMarketRepository(
      onList: (call) => call.cursor == null
          ? page(<String>['A', 'B'], next: 'c1')
          : page(<String>['C']),
    );
    navigation = FakeNavigationService();
  });

  tearDown(Get.reset);

  Future<MarketsViewModel> open(
    WidgetTester tester, {
    double textScale = 1,
    bool marketSort = false,
    MarketCategory? category,
  }) async {
    final flags = FeatureFlagService(flavor: Flavor.dev);
    final viewModel = Get.put<MarketsViewModel>(
      MarketsViewModel(
        markets: markets,
        config: FakeConfigRepository(
          attributionText: 'Sample attribution.',
          marketSort: marketSort,
        )..flags = flags,
        flags: flags,
        navigation: navigation,
        analytics: RecordingAnalyticsService(),
        initialCategory: category,
      ),
    );
    await pumpScreen(tester, const MarketsView(), textScale: textScale);
    await tester.pump();
    await tester.pump();
    return viewModel;
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pump();
    await tester.tap(finder);
    await tester.pump();
  }

  Finder chip(String label) =>
      find.widgetWithText(ChoiceChip, label, skipOffstage: false);

  testWidgets('search offers no keyboard suggestions (Sprint 20)', (
    tester,
  ) async {
    await open(tester);
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.autocorrect, isFalse);
    expect(field.enableSuggestions, isFalse);
    expect(field.enableIMEPersonalizedLearning, isFalse);
  });

  for (final scale in <double>[1, 2]) {
    testWidgets('the list, search and chips at ${scale}x text', (tester) async {
      await open(tester, textScale: scale);
      await expectAccessibleScreen(tester);

      expect(find.text('Sample market A'), findsOneWidget);
      expect(find.text('Search markets'), findsOneWidget);
      expect(chip('All'), findsOneWidget);
      expect(find.byType(AppNavigationBar), findsOneWidget);
      expect(find.byTooltip('Sort'), findsNothing);
    });

    testWidgets('no results at ${scale}x text, and clearing the filters', (
      tester,
    ) async {
      markets.onList = (_) => page(const <String>[]);
      await open(tester, textScale: scale, category: MarketCategory.economy);

      expect(find.text('No results'), findsOneWidget);
      expect(
        find.text('No markets match. Try other words or another category.'),
        findsOneWidget,
      );
      await tap(tester, find.text('Clear search and filters'));
      expect(markets.listCalls.last.query, MarketQuery());
    });

    testWidgets('no markets at ${scale}x text, and Retry', (tester) async {
      markets.onList = (_) => page(const <String>[]);
      await open(tester, textScale: scale);

      expect(
        find.text('No markets are open right now. Check back soon.'),
        findsOneWidget,
      );
      await tap(tester, find.text('Try again'));
      expect(markets.listCalls, hasLength(2));
    });

    testWidgets('a failed load at ${scale}x text, and Retry', (tester) async {
      markets.onList = (_) => const Err<MarketPage>(NetworkFailure());
      await open(tester, textScale: scale);

      expect(find.text(const NetworkFailure().messageKey.tr), findsOneWidget);
      markets.onList = (_) => page(<String>['A']);
      await tap(tester, find.text('Try again'));
      await tester.pump();
      expect(find.text('Sample market A'), findsOneWidget);
    });

    testWidgets('stale prices at ${scale}x text, and Retry', (tester) async {
      final viewModel = await open(tester, textScale: scale);
      markets.onList = (_) => const Err<MarketPage>(ServerFailure());
      await viewModel.refreshList();
      await tester.pump();

      expect(find.text('Prices may be out of date.'), findsOneWidget);
      markets.onList = (_) => page(<String>['A']);
      await tap(tester, find.text('Try again'));
      await tester.pump();
      expect(find.text('Prices may be out of date.'), findsNothing);
    });

    testWidgets('"Load more" after empty pages at ${scale}x text', (
      tester,
    ) async {
      markets.onList = (call) {
        final index = call.cursor == null ? 0 : int.parse(call.cursor!);
        return index == 8
            ? page(<String>['FOUND'])
            : page(const <String>[], next: '${index + 1}');
      };
      await open(tester, textScale: scale);
      expect(markets.listCalls, hasLength(6));

      await tap(tester, find.text('Load more'));
      await tester.pump();
      expect(markets.listCalls, hasLength(9));
      expect(find.text('Sample market FOUND'), findsOneWidget);
    });
  }

  testWidgets('the credit leads the list, on screen without scrolling', (
    tester,
  ) async {
    await open(tester);
    await tester.pump();

    final credit = find.text('Sample attribution.');
    expect(credit, findsOneWidget);
    expect(
      tester.getTopLeft(credit).dy,
      lessThan(tester.getTopLeft(find.text('Sample market A')).dy),
    );
  });

  testWidgets('the end of the list loads the next page by itself', (
    tester,
  ) async {
    await open(tester);
    await tester.pump();

    expect(markets.listCalls.map((call) => call.cursor), <String?>[null, 'c1']);
    expect(find.text('Sample market C'), findsOneWidget);
    await tester.drag(find.byType(Scrollable).last, const Offset(0, -3000));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('a failed page offers Retry', (tester) async {
    markets.onList = (call) => call.cursor == null
        ? page(<String>['A'], next: 'c1')
        : const Err<MarketPage>(NetworkFailure());
    await open(tester);
    await tester.pump();

    expect(find.text("Couldn't load more markets."), findsOneWidget);
    markets.onList = (call) => page(<String>['B']);
    await tap(tester, find.text('Try again'));
    await tester.pump();
    expect(find.text('Sample market B'), findsOneWidget);
    expect(markets.listCalls, hasLength(3));
  });

  testWidgets('shows a spinner while loading', (tester) async {
    markets.hold = true;
    await open(tester);

    expect(find.bySemanticsLabel('Loading'), findsOneWidget);
  });

  testWidgets('typing searches after a pause; the clear button resets', (
    tester,
  ) async {
    await open(tester);
    await tester.enterText(find.byType(TextField), 'sample');
    await tester.pump(const Duration(milliseconds: 299));
    expect(
      markets.listCalls.where((call) => call.cursor == null),
      hasLength(1),
    );

    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump();
    expect(markets.listCalls.last.query.search, 'sample');
    await expectAccessibleScreen(tester);

    await tap(tester, find.byTooltip('Clear search'));
    await tester.pump();
    expect(find.text('sample'), findsNothing);
    expect(markets.listCalls.last.query.search, isNull);
    expect(find.byTooltip('Clear search'), findsNothing);
  });

  testWidgets('the search key searches at once', (tester) async {
    await open(tester);
    await tester.enterText(find.byType(TextField), 'sample');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();

    expect(markets.listCalls.last.query.search, 'sample');
  });

  testWidgets('the search box takes at most 64 characters', (tester) async {
    await open(tester);
    await tester.enterText(find.byType(TextField), 'a' * 80);
    await tester.pump();

    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      'a' * MarketQuery.maxSearchLength,
    );
    await tester.pump(MarketsViewModel.searchDebounce);
    expect(
      markets.listCalls.last.query.search,
      'a' * MarketQuery.maxSearchLength,
    );
  });

  testWidgets('a chip filters at once', (tester) async {
    await open(tester);
    await tap(tester, chip('Culture'));

    expect(
      markets.listCalls.last.query,
      MarketQuery(category: MarketCategory.culture),
    );
  });

  testWidgets('clearing the filters empties the search box', (tester) async {
    final viewModel = await open(tester);
    await tester.enterText(find.byType(TextField), 'sample');
    viewModel.clearFilters();
    await tester.pump();

    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );
    await tester.pump(MarketsViewModel.searchDebounce);
  });

  testWidgets('Escape closes Sort without changing the order', (tester) async {
    await open(tester, marketSort: true);
    await tap(tester, find.byTooltip('Sort'));
    await tester.pumpAndSettle();
    expect(find.text('Most traded'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Most traded'), findsNothing);
    expect(markets.listCalls.every((call) => call.query.sort == null), isTrue);
  });

  testWidgets('with the server flag on, the sort menu orders the list', (
    tester,
  ) async {
    await open(tester, marketSort: true);

    await tap(tester, find.byTooltip('Sort'));
    await tester.pumpAndSettle();
    expect(find.text('Default order'), findsOneWidget);
    await expectAccessibleScreen(tester);
    expect(find.text('Closing soon'), findsOneWidget);
    await tester.tap(
      find.widgetWithText(CheckedPopupMenuItem<int>, 'Most traded'),
    );
    await tester.pumpAndSettle();
    expect(markets.listCalls.last.query.sort, MarketSort.volume);

    await tap(tester, find.byTooltip('Sort'));
    await tester.pumpAndSettle();
    final checked = tester.widget<CheckedPopupMenuItem<int>>(
      find.widgetWithText(CheckedPopupMenuItem<int>, 'Most traded'),
    );
    expect(checked.checked, isTrue);
    await tester.tap(
      find.widgetWithText(CheckedPopupMenuItem<int>, 'Default order'),
    );
    await tester.pumpAndSettle();
    expect(markets.listCalls.last.query.sort, isNull);
  });

  testWidgets('opens a market and a tab', (tester) async {
    await open(tester);
    await tap(tester, find.text('Sample market A'));
    await tap(tester, find.text('Home'));

    expect(navigation.calls, <NavigationCall>[
      (method: 'toNamed', route: Routes.marketDetailOf('A'), arguments: null),
      (method: 'offAllNamed', route: Routes.home, arguments: null),
    ]);
  });

  testWidgets('pull to refresh skips the cache', (tester) async {
    await open(tester);
    await tester.pump();

    await tester.fling(
      find.text('Sample market A'),
      const Offset(0, 400),
      1000,
    );
    await tester.pumpAndSettle();

    final refreshes = markets.listCalls.where((call) => call.refresh);
    expect(refreshes, hasLength(1));
    expect(refreshes.single.cursor, isNull);
    expect(find.text('Sample market A'), findsOneWidget);
  });
}

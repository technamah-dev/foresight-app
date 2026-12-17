import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/app/widgets/app_navigation_bar.dart';
import 'package:foresight/core/config/feature_flags.dart';
import 'package:foresight/core/config/flavor.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/services/analytics_service.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/market_page.dart';
import 'package:foresight/data/models/market_query.dart';
import 'package:foresight/modules/markets/markets_view_model.dart';

import '../../helpers/fake_market_repository.dart';
import '../../helpers/fake_navigation_service.dart';
import '../../helpers/recording_analytics_service.dart';

MarketSummary market(String ticker) => MarketSummary(
  ticker: ticker,
  eventTicker: 'SAMPLE',
  seriesTicker: 'SAMPLE',
  title: 'Sample market $ticker',
  category: 'economy',
  status: MarketStatus.open,
);

Result<MarketPage> page(List<String> tickers, {String? next}) => Ok<MarketPage>(
  MarketPage(
    markets: <MarketSummary>[for (final ticker in tickers) market(ticker)],
    nextCursor: next,
  ),
);

/// Pages by cursor: null is the first page.
Result<MarketPage> Function(ListCall call) pages(
  Map<String?, Result<MarketPage>> byCursor,
) =>
    (call) => byCursor[call.cursor]!;

void main() {
  late FakeMarketRepository markets;
  late FakeConfigRepository config;
  late FeatureFlagService flags;
  late FakeNavigationService navigation;
  late RecordingAnalyticsService analytics;

  MarketsViewModel make({MarketCategory? initialCategory}) => MarketsViewModel(
    markets: markets,
    config: config,
    flags: flags,
    navigation: navigation,
    analytics: analytics,
    initialCategory: initialCategory,
  );

  List<String> shown(MarketsViewModel viewModel) => <String>[
    for (final market
        in (viewModel.state.value as ViewData<List<MarketSummary>>).data)
      market.ticker,
  ];

  setUp(() {
    markets = FakeMarketRepository(
      onList: pages(<String?, Result<MarketPage>>{
        null: page(<String>['A', 'B'], next: 'c1'),
        'c1': page(<String>['C']),
      }),
    );
    flags = FeatureFlagService(flavor: Flavor.dev);
    config = FakeConfigRepository(attributionText: 'Sample attribution.')
      ..flags = flags;
    navigation = FakeNavigationService();
    analytics = RecordingAnalyticsService();
  });

  group('first page', () {
    test('loads the first page, with the category it opened with', () async {
      final viewModel = make(initialCategory: MarketCategory.weather);
      expect(viewModel.state.value, isA<ViewLoading<List<MarketSummary>>>());

      viewModel.onReady();
      await pumpEventQueue();

      expect(
        markets.listCalls.single.query,
        MarketQuery(category: MarketCategory.weather),
      );
      expect(markets.listCalls.single.cursor, isNull);
      expect(shown(viewModel), <String>['A', 'B']);
      expect(viewModel.hasMore.value, isTrue);
      expect(viewModel.canLoadMore, isTrue);
      expect(viewModel.isFiltered, isTrue);
      expect(viewModel.attribution.value, 'Sample attribution.');
      expect(viewModel.sortEnabled.value, isFalse);
      expect(analytics.events, isEmpty);
    });

    test('a failure shows the error, and Retry loads again', () async {
      markets.onList = (_) => const Err<MarketPage>(NetworkFailure());
      final viewModel = make()..onReady();
      await pumpEventQueue();
      expect(viewModel.state.value, isA<ViewFailure<List<MarketSummary>>>());

      markets.onList = (_) => page(<String>['A']);
      await viewModel.reload();
      expect(shown(viewModel), <String>['A']);
      expect(viewModel.hasMore.value, isFalse);
    });

    test('no markets and no more pages is "no results"', () async {
      markets.onList = (_) => page(const <String>[]);
      final viewModel = make()..onReady();
      await pumpEventQueue();

      expect(viewModel.state.value, isA<ViewEmpty<List<MarketSummary>>>());
      expect(viewModel.isFiltered, isFalse);
    });

    test('without a config, there is no attribution and no sort', () async {
      config = FakeConfigRepository(failure: const NetworkFailure());
      final viewModel = make()..onReady();
      await pumpEventQueue();

      expect(viewModel.attribution.value, isNull);
      expect(viewModel.sortEnabled.value, isFalse);
      expect(shown(viewModel), <String>['A', 'B']);
    });
  });

  group('search', () {
    test('waits 300 ms after the last keystroke, then searches once', () {
      fakeAsync((async) {
        final viewModel = make()..onReady();
        async.flushMicrotasks();

        viewModel.search('s');
        async.elapse(const Duration(milliseconds: 200));
        viewModel.search('sa');
        async.elapse(const Duration(milliseconds: 299));
        expect(markets.listCalls, hasLength(1));

        async.elapse(const Duration(milliseconds: 1));
        expect(markets.listCalls, hasLength(2));
        expect(markets.listCalls.last.query, MarketQuery(search: 'sa'));
        expect(viewModel.searchText.value, 'sa');
        expect(analytics.events, <Matcher>[isA<MarketsSearched>()]);
        expect(viewModel.isFiltered, isTrue);
      });
    });

    test('under two characters, or the same words, runs no search', () {
      fakeAsync((async) {
        final viewModel = make()..onReady();
        async.flushMicrotasks();

        viewModel.search('s');
        async.elapse(MarketsViewModel.searchDebounce);
        viewModel.search('  ');
        async.elapse(MarketsViewModel.searchDebounce);
        expect(markets.listCalls, hasLength(1));

        viewModel.search(' sample ');
        async.elapse(MarketsViewModel.searchDebounce);
        viewModel.search('sample');
        async.elapse(MarketsViewModel.searchDebounce);
        expect(markets.listCalls, hasLength(2));
        expect(markets.listCalls.last.query.search, 'sample');
        expect(analytics.events, hasLength(1));
      });
    });

    test('the search key runs it at once; clearing goes back', () async {
      final viewModel = make()..onReady();
      await pumpEventQueue();

      viewModel
        ..search('sample')
        ..searchNow();
      await pumpEventQueue();
      expect(markets.listCalls.last.query, MarketQuery(search: 'sample'));

      viewModel.clearSearch();
      await pumpEventQueue();
      expect(viewModel.searchText.value, isEmpty);
      expect(markets.listCalls.last.query, MarketQuery());
      expect(markets.listCalls, hasLength(3));
      expect(analytics.events.whereType<MarketsSearched>(), hasLength(1));
    });

    test('never sends the search text to analytics', () async {
      final viewModel = make()..onReady();
      await pumpEventQueue();
      viewModel
        ..search('my secret words')
        ..searchNow();
      await pumpEventQueue();

      for (final event in analytics.events) {
        expect(event.parameters.values, isNot(contains('my secret words')));
      }
    });
  });

  group('category and sort', () {
    test('a category applies at once, with any pending search', () {
      fakeAsync((async) {
        final viewModel = make()..onReady();
        async.flushMicrotasks();

        viewModel
          ..search('sample')
          ..selectCategory(MarketCategory.crypto);
        async.flushMicrotasks();
        expect(
          markets.listCalls.last.query,
          MarketQuery(category: MarketCategory.crypto, search: 'sample'),
        );

        async.elapse(const Duration(seconds: 1));
        expect(markets.listCalls, hasLength(2));

        viewModel
          ..selectCategory(MarketCategory.crypto)
          ..selectCategory(null);
        async.flushMicrotasks();
        expect(markets.listCalls, hasLength(3));
        expect(
          analytics.events.whereType<MarketsFiltered>().map(
            (event) => event.category,
          ),
          <String>['crypto', 'all'],
        );
      });
    });

    test('sort waits for the server flag', () async {
      final viewModel = make()..onReady();
      await pumpEventQueue();
      viewModel.selectSort(MarketSort.volume);
      await pumpEventQueue();
      expect(markets.listCalls, hasLength(1));
      expect(viewModel.sort.value, isNull);
    });

    test('with the flag on, a new order reloads and is sent', () async {
      config = FakeConfigRepository(marketSort: true)..flags = flags;
      final viewModel = make()..onReady();
      await pumpEventQueue();
      expect(viewModel.sortEnabled.value, isTrue);
      expect(markets.listCalls.single.query.sort, isNull);

      viewModel.selectSort(MarketSort.closingSoon);
      await pumpEventQueue();
      expect(markets.listCalls.last.query.sort, MarketSort.closingSoon);

      viewModel
        ..selectSort(MarketSort.closingSoon)
        ..selectSort(null);
      await pumpEventQueue();
      expect(markets.listCalls, hasLength(3));
      expect(markets.listCalls.last.query.sort, isNull);
    });

    test('clearing the filters drops search and category', () async {
      final viewModel = make(initialCategory: MarketCategory.culture)
        ..onReady();
      await pumpEventQueue();
      viewModel
        ..search('sample')
        ..clearFilters();
      await pumpEventQueue();

      expect(viewModel.searchText.value, isEmpty);
      expect(viewModel.category.value, isNull);
      expect(markets.listCalls.last.query, MarketQuery());
      expect(markets.listCalls, hasLength(2));

      viewModel.clearFilters();
      await pumpEventQueue();
      expect(markets.listCalls, hasLength(2));
    });
  });

  group('paging', () {
    test('loads the next page once, and stops at the last', () async {
      final viewModel = make()..onReady();
      await pumpEventQueue();

      markets.hold = true;
      final first = viewModel.loadMore();
      final second = viewModel.loadMore();
      expect(viewModel.loadingMore.value, isTrue);
      expect(viewModel.canLoadMore, isFalse);
      markets.release();
      await Future.wait(<Future<void>>[first, second]);

      expect(markets.listCalls.map((call) => call.cursor), <String?>[
        null,
        'c1',
      ]);
      expect(shown(viewModel), <String>['A', 'B', 'C']);
      expect(viewModel.hasMore.value, isFalse);
      expect(viewModel.loadingMore.value, isFalse);

      markets.hold = false;
      await viewModel.loadMore();
      expect(markets.listCalls, hasLength(2));
    });

    test('a failed page keeps the list and offers Retry', () async {
      final viewModel = make()..onReady();
      await pumpEventQueue();
      final good = markets.onList;

      markets.onList = (_) => const Err<MarketPage>(NetworkFailure());
      await viewModel.loadMore();
      expect(viewModel.loadMoreFailed.value, isTrue);
      expect(viewModel.canLoadMore, isFalse);
      expect(shown(viewModel), <String>['A', 'B']);

      markets.onList = good;
      await viewModel.loadMore();
      expect(viewModel.loadMoreFailed.value, isFalse);
      expect(shown(viewModel), <String>['A', 'B', 'C']);
    });

    test('skips empty filtered pages by itself', () async {
      markets.onList = pages(<String?, Result<MarketPage>>{
        null: page(const <String>[], next: 'c1'),
        'c1': page(const <String>[], next: 'c2'),
        'c2': page(<String>['A'], next: 'c3'),
      });
      final viewModel = make()..onReady();
      await pumpEventQueue();

      expect(markets.listCalls, hasLength(3));
      expect(shown(viewModel), <String>['A']);
      expect(viewModel.waitingForLoadMore.value, isFalse);
      expect(viewModel.hasMore.value, isTrue);
    });

    test('empty pages to the end are "no results"', () async {
      markets.onList = pages(<String?, Result<MarketPage>>{
        null: page(const <String>[], next: 'c1'),
        'c1': page(const <String>[]),
      });
      final viewModel = make()..onReady();
      await pumpEventQueue();

      expect(viewModel.state.value, isA<ViewEmpty<List<MarketSummary>>>());
    });

    test('after five empty pages in a row, waits for "Load more"', () async {
      markets.onList = (call) {
        final index = call.cursor == null ? 0 : int.parse(call.cursor!);
        return index == 9
            ? page(<String>['FOUND'])
            : page(const <String>[], next: '${index + 1}');
      };
      final viewModel = make()..onReady();
      await pumpEventQueue();

      expect(markets.listCalls, hasLength(1 + MarketsViewModel.maxAutoPages));
      expect(viewModel.waitingForLoadMore.value, isTrue);
      expect(viewModel.canLoadMore, isFalse);
      expect(shown(viewModel), isEmpty);
      expect(viewModel.hasMore.value, isTrue);

      await viewModel.loadMore();
      expect(markets.listCalls, hasLength(10));
      expect(shown(viewModel), <String>['FOUND']);
      expect(viewModel.waitingForLoadMore.value, isFalse);
    });

    test('empty pages after some results keep the results on screen', () async {
      markets.onList = (call) => switch (call.cursor) {
        null => page(<String>['A'], next: '1'),
        final cursor => page(
          const <String>[],
          next: '${int.parse(cursor) + 1}',
        ),
      };
      final viewModel = make()..onReady();
      await pumpEventQueue();
      expect(shown(viewModel), <String>['A']);

      await viewModel.loadMore();
      expect(
        markets.listCalls,
        hasLength(1 + 1 + MarketsViewModel.maxAutoPages),
      );
      expect(shown(viewModel), <String>['A']);
      expect(viewModel.waitingForLoadMore.value, isTrue);
    });
  });

  group('refresh', () {
    test('reloads the first page past the cache', () async {
      final viewModel = make()..onReady();
      await pumpEventQueue();
      await viewModel.loadMore();
      expect(shown(viewModel), <String>['A', 'B', 'C']);

      await viewModel.refreshList();
      expect(markets.listCalls.last.refresh, isTrue);
      expect(markets.listCalls.last.cursor, isNull);
      expect(shown(viewModel), <String>['A', 'B']);
      expect(viewModel.hasMore.value, isTrue);
    });

    test('a failure keeps the list and marks it stale', () async {
      final viewModel = make()..onReady();
      await pumpEventQueue();
      final good = markets.onList;

      markets.onList = (_) => const Err<MarketPage>(NetworkFailure());
      await viewModel.refreshList();
      expect(shown(viewModel), <String>['A', 'B']);
      expect(viewModel.stale.value, isTrue);

      markets.onList = good;
      await viewModel.refreshList();
      expect(viewModel.stale.value, isFalse);
    });

    test('a failure with nothing listed shows the error', () async {
      markets.onList = (_) => page(const <String>[]);
      final viewModel = make()..onReady();
      await pumpEventQueue();

      markets.onList = (_) => const Err<MarketPage>(ServerFailure());
      await viewModel.refreshList();
      expect(viewModel.state.value, isA<ViewFailure<List<MarketSummary>>>());
    });
  });

  group('late answers', () {
    test('an answer for an old query is dropped', () async {
      markets.hold = true;
      final viewModel = make()..onReady();
      await pumpEventQueue();
      viewModel.selectCategory(MarketCategory.economy);
      await pumpEventQueue();
      expect(markets.held, hasLength(2));

      markets.held[1].$2.complete(page(<String>['NEW']));
      await pumpEventQueue();
      markets.held[0].$2.complete(page(<String>['OLD']));
      await pumpEventQueue();

      expect(shown(viewModel), <String>['NEW']);
    });

    test('a page for an old query is dropped', () async {
      final viewModel = make()..onReady();
      await pumpEventQueue();

      markets.hold = true;
      final more = viewModel.loadMore();
      await pumpEventQueue();
      markets.hold = false;
      viewModel.selectCategory(MarketCategory.crypto);
      await pumpEventQueue();

      markets.held.single.$2.complete(page(<String>['STALE']));
      await more;
      expect(shown(viewModel), <String>['A', 'B']);
      expect(viewModel.loadingMore.value, isFalse);
    });

    test('closing cancels a pending search and drops late answers', () {
      fakeAsync((async) {
        final viewModel = make()..onReady();
        async.flushMicrotasks();
        markets.hold = true;
        unawaited(viewModel.refreshList());
        viewModel
          ..search('sample')
          ..onClose();

        markets.release();
        async
          ..flushMicrotasks()
          ..elapse(const Duration(seconds: 1));
        expect(markets.listCalls, hasLength(2));
        expect(viewModel.stale.value, isFalse);
      });
    });
  });

  test('opens a market and the other tabs', () {
    make()
      ..openMarket(market('SAMPLE-IDX-27JAN13'))
      ..selectTab(AppTab.home)
      ..selectTab(AppTab.portfolio);

    expect(navigation.calls, <NavigationCall>[
      (
        method: 'toNamed',
        route: Routes.marketDetailOf('SAMPLE-IDX-27JAN13'),
        arguments: null,
      ),
      (method: 'offAllNamed', route: Routes.home, arguments: null),
      (method: 'offAllNamed', route: Routes.portfolio, arguments: null),
    ]);
  });
}

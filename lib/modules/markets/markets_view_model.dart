import 'dart:async';

import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/app/widgets/app_navigation_bar.dart';
import 'package:foresight/core/config/feature_flags.dart';
import 'package:foresight/core/services/analytics_service.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/market_page.dart';
import 'package:foresight/data/models/market_query.dart';
import 'package:foresight/data/repositories/config_repository.dart';
import 'package:foresight/data/repositories/market_repository.dart';
import 'package:get/get.dart';

/// The market list: search, category, optional sort, and paging.
///
/// `state` is about the first page: loading (also while empty filtered
/// pages are skipped), the error, "no results" (no markets and no more
/// pages), or the markets so far. The flags below it describe the paging
/// row at the end of the list.
class MarketsViewModel extends GetxController {
  MarketsViewModel({
    required this._markets,
    required this._config,
    required this._flags,
    required this._navigation,
    required this._analytics,
    MarketCategory? initialCategory,
  }) : category = Rxn<MarketCategory>(initialCategory);

  static const Duration searchDebounce = Duration(milliseconds: 300);

  /// Empty filtered pages loaded in a row before asking the user.
  static const int maxAutoPages = 5;

  final MarketRepository _markets;
  final ConfigRepository _config;
  final FeatureFlagService _flags;
  final NavigationService _navigation;
  final AnalyticsService _analytics;

  final Rxn<MarketCategory> category;

  /// What the search field holds; the query follows it after the debounce.
  final RxString searchText = ''.obs;
  final Rxn<MarketSort> sort = Rxn<MarketSort>();

  /// The server can sort (the `marketSort` flag, read from `GET /config`).
  final RxBool sortEnabled = false.obs;
  final RxnString attribution = RxnString();

  final Rx<ViewState<List<MarketSummary>>> state =
      Rx<ViewState<List<MarketSummary>>>(
        const ViewLoading<List<MarketSummary>>(),
      );
  final RxBool hasMore = false.obs;
  final RxBool loadingMore = false.obs;
  final RxBool loadMoreFailed = false.obs;

  /// Too many empty pages in a row: the list waits for "Load more".
  final RxBool waitingForLoadMore = false.obs;

  /// A refresh failed: what is on screen may be out of date.
  final RxBool stale = false.obs;

  MarketQuery _query = MarketQuery();
  final List<MarketSummary> _items = <MarketSummary>[];
  String? _cursor;
  int _emptyRun = 0;

  /// Bumped by every new query and refresh: an answer for an older one is
  /// dropped.
  int _generation = 0;
  Timer? _debounce;

  /// A search or a category narrows the list.
  bool get isFiltered => _query.search != null || _query.category != null;

  /// The paging row should fetch the next page by itself.
  bool get canLoadMore =>
      hasMore.value &&
      !loadingMore.value &&
      !loadMoreFailed.value &&
      !waitingForLoadMore.value;

  @override
  void onReady() {
    super.onReady();
    _query = _buildQuery();
    unawaited(reload());
    unawaited(_loadConfig());
  }

  Future<void> _loadConfig() async {
    if (await _config.load() case Ok(:final value)) {
      attribution.value = value.attributionText;
      sortEnabled.value = _flags.isEnabled(Feature.marketSort);
    }
  }

  MarketQuery _buildQuery() => MarketQuery(
    category: category.value,
    search: searchText.value,
    sort: sortEnabled.value ? sort.value : null,
  );

  /// Runs the search [searchDebounce] after the last keystroke.
  void search(String text) {
    searchText.value = text;
    _debounce?.cancel();
    _debounce = Timer(searchDebounce, _applyQuery);
  }

  /// Runs the search now, as when the keyboard's search key is pressed.
  void searchNow() {
    _debounce?.cancel();
    _applyQuery();
  }

  void clearSearch() {
    _debounce?.cancel();
    searchText.value = '';
    _applyQuery();
  }

  /// The "no results" action: back to every market.
  void clearFilters() {
    _debounce?.cancel();
    searchText.value = '';
    category.value = null;
    _applyQuery();
  }

  void selectCategory(MarketCategory? value) {
    if (value == category.value) return;
    category.value = value;
    _analytics.track(MarketsFiltered(category: value?.apiValue ?? 'all'));
    _debounce?.cancel();
    _applyQuery();
  }

  /// Null is the server's own order. Ignored unless the server can sort.
  void selectSort(MarketSort? value) {
    if (!sortEnabled.value || value == sort.value) return;
    sort.value = value;
    _debounce?.cancel();
    _applyQuery();
  }

  void _applyQuery() {
    final next = _buildQuery();
    if (next == _query) return;
    if (next.search != null && next.search != _query.search) {
      _analytics.track(const MarketsSearched());
    }
    _query = next;
    unawaited(reload());
  }

  /// Loads the first page of the current query, replacing the list.
  Future<void> reload() async {
    final generation = _restart();
    state.value = const ViewLoading<List<MarketSummary>>();
    final result = await _markets.list(_query);
    if (generation != _generation) return;
    switch (result) {
      case Ok(:final value):
        _items.clear();
        await _take(value, generation);
      case Err(:final failure):
        state.value = ViewFailure<List<MarketSummary>>(failure);
    }
  }

  /// Pull to refresh: the first page again, past the cache. A failure keeps
  /// the list on screen and marks it stale.
  Future<void> refreshList() async {
    final generation = _restart();
    final result = await _markets.list(_query, refresh: true);
    if (generation != _generation) return;
    switch (result) {
      case Ok(:final value):
        _items.clear();
        await _take(value, generation);
      case Err(:final failure):
        if (state.value is ViewData<List<MarketSummary>>) {
          stale.value = true;
        } else {
          state.value = ViewFailure<List<MarketSummary>>(failure);
        }
    }
  }

  /// The next page, when there is one and none is loading. The paging row
  /// calls it when it comes into view, and "Load more" and Retry call it.
  Future<void> loadMore() async {
    final cursor = _cursor;
    if (cursor == null || loadingMore.value) return;
    loadMoreFailed.value = false;
    waitingForLoadMore.value = false;
    _emptyRun = 0;
    await _next(cursor, _generation);
  }

  Future<void> _next(String cursor, int generation) async {
    loadingMore.value = true;
    final result = await _markets.list(_query, cursor: cursor);
    if (generation != _generation) return;
    loadingMore.value = false;
    switch (result) {
      case Ok(:final value):
        await _take(value, generation);
      case Err():
        loadMoreFailed.value = true;
        _publish();
    }
  }

  /// Adds [page], then loads the next page by itself while pages come back
  /// empty, up to [maxAutoPages] in a row.
  Future<void> _take(MarketPage page, int generation) async {
    _items.addAll(page.markets);
    _cursor = page.nextCursor;
    hasMore.value = page.hasMore;
    stale.value = false;
    final cursor = page.nextCursor;
    if (page.markets.isNotEmpty || cursor == null) {
      _emptyRun = 0;
      _publish();
      return;
    }
    _emptyRun++;
    if (_emptyRun <= maxAutoPages) {
      if (_items.isNotEmpty) _publish();
      await _next(cursor, generation);
    } else {
      waitingForLoadMore.value = true;
      _publish();
    }
  }

  void _publish() {
    state.value = _items.isEmpty && _cursor == null
        ? const ViewEmpty<List<MarketSummary>>()
        : ViewData<List<MarketSummary>>(
            List<MarketSummary>.unmodifiable(_items),
          );
  }

  /// Starts over for a new answer to the first page.
  int _restart() {
    _cursor = null;
    _emptyRun = 0;
    hasMore.value = false;
    loadingMore.value = false;
    loadMoreFailed.value = false;
    waitingForLoadMore.value = false;
    return ++_generation;
  }

  void openMarket(MarketSummary market) =>
      unawaited(_navigation.toNamed(Routes.marketDetailOf(market.ticker)));

  void selectTab(AppTab tab) => unawaited(_navigation.offAllNamed(tab.route));

  @override
  void onClose() {
    _debounce?.cancel();
    _generation++;
    super.onClose();
  }
}

import 'dart:async';

import 'package:foresight/app/market_titles.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/practice.dart';
import 'package:foresight/data/repositories/market_repository.dart';
import 'package:foresight/data/repositories/trading_repository.dart';
import 'package:get/get.dart';

/// The practice activity (Sprint 4 spec §4): buys, sells, payouts and the
/// starting points, newest first and by day, a page at a time.
class ActivityViewModel extends GetxController {
  ActivityViewModel({required this._trading, required MarketRepository markets})
    : titles = MarketTitles(markets);

  final TradingRepository _trading;

  /// The items' market titles.
  final MarketTitles titles;

  /// The items so far; [ViewEmpty] when there are none.
  final Rx<ViewState<List<ActivityItem>>> state =
      Rx<ViewState<List<ActivityItem>>>(
        const ViewLoading<List<ActivityItem>>(),
      );

  /// There is another page.
  final RxBool hasMore = false.obs;

  /// The next page is on its way.
  final RxBool loadingMore = false.obs;

  /// The last Load more failed; shown until the next try.
  final Rxn<AppFailure> moreError = Rxn<AppFailure>();

  String? _cursor;
  int _generation = 0;
  bool _closed = false;

  @override
  void onReady() {
    super.onReady();
    // GetX runs onReady after a frame; the page may be gone by then.
    if (_closed) return;
    unawaited(load());
  }

  /// A refresh failed: the items shown may be out of date.
  final RxBool stale = false.obs;

  /// The first page. Retry calls this again.
  Future<void> load() => _load(keep: false);

  /// Pull to refresh: starts again from the first page. A failure keeps the
  /// items on screen and marks them stale (Sprint 18 spec T2, T3).
  Future<void> reload() => _load(keep: true);

  Future<void> _load({required bool keep}) async {
    final generation = ++_generation;
    final keeping = keep && state.value is ViewData<List<ActivityItem>>;
    if (!keeping) state.value = const ViewLoading<List<ActivityItem>>();
    loadingMore.value = false;
    moreError.value = null;
    final result = await _trading.activity();
    if (_closed || generation != _generation) return;
    switch (result) {
      case Ok(:final value):
        stale.value = false;
        _cursor = value.cursor;
        hasMore.value = value.hasMore;
        state.value = value.items.isEmpty
            ? const ViewEmpty<List<ActivityItem>>()
            : ViewData<List<ActivityItem>>(value.items);
        titles.load(_tickers(value.items));
      case Err(:final failure):
        if (keeping) {
          stale.value = true;
        } else {
          stale.value = false;
          state.value = ViewFailure<List<ActivityItem>>(failure);
        }
    }
  }

  /// The next page, under the items so far. An item already shown is not
  /// shown twice.
  Future<void> loadMore() async {
    final cursor = _cursor;
    if (cursor == null ||
        loadingMore.value ||
        state.value is! ViewData<List<ActivityItem>>) {
      return;
    }
    final generation = _generation;
    loadingMore.value = true;
    moreError.value = null;
    final result = await _trading.activity(cursor: cursor);
    if (_closed || generation != _generation) return;
    loadingMore.value = false;
    switch (result) {
      case Ok(:final value):
        final shown = _items;
        final known = <String>{for (final item in shown) item.id};
        _cursor = value.cursor;
        hasMore.value = value.hasMore;
        state.value = ViewData<List<ActivityItem>>(
          List<ActivityItem>.unmodifiable(<ActivityItem>[
            ...shown,
            ...value.items.where((item) => !known.contains(item.id)),
          ]),
        );
        titles.load(_tickers(value.items));
      case Err(:final failure):
        moreError.value = failure;
    }
  }

  List<ActivityItem> get _items => switch (state.value) {
    ViewData<List<ActivityItem>>(:final data) => data,
    _ => const <ActivityItem>[],
  };

  static Iterable<String> _tickers(List<ActivityItem> items) => <String>{
    for (final item in items) ?item.ticker,
  };

  /// Only the first row of each local day needs a heading. Compare with
  /// the preceding item, including when a page starts mid-day.
  static DateTime? headingAt(List<ActivityItem> items, int index) {
    final local = items[index].occurredAt.toLocal();
    if (index > 0) {
      final previous = items[index - 1].occurredAt.toLocal();
      if (local.year == previous.year &&
          local.month == previous.month &&
          local.day == previous.day) {
        return null;
      }
    }
    return DateTime(local.year, local.month, local.day);
  }

  @override
  void onClose() {
    _closed = true;
    titles.close();
    super.onClose();
  }
}

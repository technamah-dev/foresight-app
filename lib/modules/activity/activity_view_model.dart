import 'dart:async';

import 'package:foresight/app/market_titles.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/practice.dart';
import 'package:foresight/data/repositories/market_repository.dart';
import 'package:foresight/data/repositories/trading_repository.dart';
import 'package:get/get.dart';

/// One day of the activity: its date and its items, newest first.
final class ActivityDay {
  const ActivityDay(this.date, this.items);

  /// Midnight, in the device's time zone.
  final DateTime date;
  final List<ActivityItem> items;
}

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

  /// The first page. Retry calls this again.
  Future<void> load() async {
    final generation = ++_generation;
    state.value = const ViewLoading<List<ActivityItem>>();
    loadingMore.value = false;
    moreError.value = null;
    final result = await _trading.activity();
    if (_closed || generation != _generation) return;
    switch (result) {
      case Ok(:final value):
        _cursor = value.cursor;
        hasMore.value = value.hasMore;
        state.value = value.items.isEmpty
            ? const ViewEmpty<List<ActivityItem>>()
            : ViewData<List<ActivityItem>>(value.items);
        titles.load(_tickers(value.items));
      case Err(:final failure):
        state.value = ViewFailure<List<ActivityItem>>(failure);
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

  /// The items by day in the device's time zone, newest first.
  List<ActivityDay> get days {
    final days = <ActivityDay>[];
    for (final item in _items) {
      final local = item.occurredAt.toLocal();
      final date = DateTime(local.year, local.month, local.day);
      if (days.isNotEmpty && days.last.date == date) {
        days.last.items.add(item);
      } else {
        days.add(ActivityDay(date, <ActivityItem>[item]));
      }
    }
    return days;
  }

  @override
  void onClose() {
    _closed = true;
    titles.close();
    super.onClose();
  }
}

import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/points.dart';
import 'package:foresight/data/models/practice.dart';
import 'package:foresight/data/models/price.dart';
import 'package:foresight/modules/activity/activity_view_model.dart';

import '../../helpers/fake_market_repository.dart';
import '../../helpers/fake_trading_repository.dart';
import '../market_detail/market_detail_view_model_test.dart'
    show detail, ticker;

ActivityItem _trade(
  String id,
  ActivityType type,
  DateTime at, {
  required String market,
  required MarketSide side,
  required int contracts,
  required Price price,
  required Points amount,
}) => ActivityItem(
  id: id,
  type: type,
  amount: amount,
  occurredAt: at,
  ticker: market,
  side: side,
  contracts: contracts,
  price: price,
);

/// A history in the device's time zone, newest first: a sell, two buys on
/// one day, two payouts and the starting points.
List<ActivityItem> history() => <ActivityItem>[
  _trade(
    'act_6',
    ActivityType.sell,
    DateTime(2026, 12, 11, 8, 30),
    market: 'SAMPLE-BTC-27JAN-100K',
    side: MarketSide.no,
    contracts: 40,
    price: Price(7400),
    amount: Points(2960),
  ),
  _trade(
    'act_5',
    ActivityType.buy,
    DateTime(2026, 12, 9, 15, 20),
    market: ticker,
    side: MarketSide.yes,
    contracts: 100,
    price: Price(4200),
    amount: Points.whole(-42),
  ),
  _trade(
    'act_4',
    ActivityType.buy,
    DateTime(2026, 12, 9, 10),
    market: ticker,
    side: MarketSide.no,
    contracts: 1,
    price: Price(4300),
    amount: Points(-43),
  ),
  _trade(
    'act_3',
    ActivityType.payout,
    DateTime(2026, 11, 28, 21),
    market: 'SAMPLE-GDP-26Q3',
    side: MarketSide.yes,
    contracts: 50,
    price: Price(10000),
    amount: Points.whole(50),
  ),
  _trade(
    'act_2',
    ActivityType.payout,
    DateTime(2026, 11, 20, 11),
    market: 'SAMPLE-NYC-SNOW-27JAN',
    side: MarketSide.no,
    contracts: 1,
    price: Price(10000),
    amount: Points.whole(1),
  ),
  ActivityItem(
    id: 'act_1',
    type: ActivityType.grant,
    amount: Points.whole(10000),
    occurredAt: DateTime(2026, 11, 15, 9),
  ),
];

/// The history in two pages: three items with a cursor, then the rest,
/// with one item of the first page again.
ActivityPage page(String? cursor) {
  final items = history();
  return cursor == null
      ? ActivityPage(items: items.sublist(0, 3), cursor: 'page-2')
      : ActivityPage(items: <ActivityItem>[items[2], ...items.sublist(3)]);
}

void main() {
  late FakeTradingRepository trading;
  late FakeMarketRepository markets;

  ActivityViewModel make() {
    final viewModel = ActivityViewModel(trading: trading, markets: markets);
    addTearDown(viewModel.onClose);
    return viewModel;
  }

  Future<ActivityViewModel> ready() async {
    final viewModel = make()..onReady();
    await pumpEventQueue();
    return viewModel;
  }

  List<ActivityItem> shown(ActivityViewModel viewModel) =>
      switch (viewModel.state.value) {
        ViewData(:final data) => data,
        _ => const <ActivityItem>[],
      };

  List<String> ids(ActivityViewModel viewModel) =>
      shown(viewModel).map((item) => item.id).toList();

  List<DateTime?> headings(ActivityViewModel viewModel) {
    final items = shown(viewModel);
    return List<DateTime?>.generate(
      items.length,
      (i) => ActivityViewModel.headingAt(items, i),
    );
  }

  setUp(() {
    trading = FakeTradingRepository()
      ..onActivity = ((cursor) => Ok<ActivityPage>(page(cursor)));
    markets = FakeMarketRepository()
      ..onDetail = ((_) => Ok<MarketDetail>(detail()));
  });

  test('loads the first page by day, and its titles', () async {
    final viewModel = make()..onReady();
    expect(viewModel.state.value, isA<ViewLoading<List<ActivityItem>>>());
    expect(headings(viewModel), isEmpty);
    await pumpEventQueue();

    expect(trading.activityCalls, <String?>[null]);
    expect(viewModel.hasMore.value, isTrue);
    expect(headings(viewModel), <DateTime?>[
      DateTime(2026, 12, 11),
      DateTime(2026, 12, 9),
      null,
    ]);
    expect(ids(viewModel), <String>['act_6', 'act_5', 'act_4']);
    expect(markets.detailCalls.map((call) => call.$1), <String>[
      'SAMPLE-BTC-27JAN-100K',
      ticker,
    ]);
  });

  test('Load more adds the next page once, without repeats', () async {
    final viewModel = await ready();
    await viewModel.loadMore();

    expect(trading.activityCalls, <String?>[null, 'page-2']);
    expect(ids(viewModel), <String>[
      'act_6',
      'act_5',
      'act_4',
      'act_3',
      'act_2',
      'act_1',
    ]);
    expect(headings(viewModel).nonNulls, hasLength(5));
    expect(viewModel.hasMore.value, isFalse);
    expect(markets.detailCalls, hasLength(4));

    await viewModel.loadMore();
    expect(trading.activityCalls, hasLength(2));
  });

  test('a failed Load more keeps the items and can be tried again', () async {
    final viewModel = await ready();
    trading.onActivity = (_) => const Err<ActivityPage>(NetworkFailure());
    await viewModel.loadMore();

    expect(viewModel.moreError.value, isA<NetworkFailure>());
    expect(viewModel.loadingMore.value, isFalse);
    expect(ids(viewModel), hasLength(3));

    trading.onActivity = (cursor) => Ok<ActivityPage>(page(cursor));
    await viewModel.loadMore();
    expect(viewModel.moreError.value, isNull);
    expect(ids(viewModel), hasLength(6));
  });

  test('one Load more at a time; a reload drops its answer', () async {
    final viewModel = await ready();
    trading.holdActivity = true;
    final more = viewModel.loadMore();
    await pumpEventQueue();
    expect(viewModel.loadingMore.value, isTrue);
    await viewModel.loadMore();
    expect(trading.activityCalls, hasLength(2));

    final reload = viewModel.load();
    await pumpEventQueue();
    expect(viewModel.loadingMore.value, isFalse);
    trading.heldActivity[0].complete(Ok<ActivityPage>(page('page-2')));
    await more;
    trading.heldActivity[1].complete(Ok<ActivityPage>(page(null)));
    await reload;

    expect(ids(viewModel), <String>['act_6', 'act_5', 'act_4']);
  });

  test('nothing to load more before the first page', () async {
    trading.onActivity = (_) => const Err<ActivityPage>(NetworkFailure());
    final viewModel = await ready();
    await viewModel.loadMore();

    expect(trading.activityCalls, hasLength(1));
  });

  test('no activity is empty', () async {
    trading.onActivity = (_) =>
        const Ok<ActivityPage>(ActivityPage(items: <ActivityItem>[]));
    final viewModel = await ready();

    expect(viewModel.state.value, isA<ViewEmpty<List<ActivityItem>>>());
    expect(viewModel.hasMore.value, isFalse);
  });

  test('a failed load shows the error, and Retry loads', () async {
    trading.onActivity = (_) => const Err<ActivityPage>(NetworkFailure());
    final viewModel = await ready();
    expect(viewModel.state.value, isA<ViewFailure<List<ActivityItem>>>());

    trading.onActivity = (cursor) => Ok<ActivityPage>(page(cursor));
    await viewModel.load();
    expect(ids(viewModel), hasLength(3));
  });

  test('an answer after a newer one, or after close, is dropped', () async {
    trading.holdActivity = true;
    final viewModel = make()..onReady();
    await pumpEventQueue();
    final retry = viewModel.load();
    await pumpEventQueue();
    trading.heldActivity[1].complete(
      const Ok<ActivityPage>(ActivityPage(items: <ActivityItem>[])),
    );
    await retry;
    trading.heldActivity[0].complete(Ok<ActivityPage>(page(null)));
    await pumpEventQueue();
    expect(viewModel.state.value, isA<ViewEmpty<List<ActivityItem>>>());

    final closing = viewModel.load();
    await pumpEventQueue();
    viewModel.onClose();
    trading.heldActivity[2].complete(Ok<ActivityPage>(page(null)));
    await closing;
    expect(viewModel.state.value, isA<ViewLoading<List<ActivityItem>>>());
  });

  test('onReady after the page closed starts nothing', () async {
    make()
      ..onClose()
      ..onReady();
    await pumpEventQueue();

    expect(trading.activityCalls, isEmpty);
  });

  group('pull to refresh (Sprint 18)', () {
    test('a failure keeps the items and marks them stale', () async {
      final viewModel = await ready();
      trading.onActivity = (_) => const Err<ActivityPage>(NetworkFailure());
      final refresh = viewModel.reload();
      expect(viewModel.state.value, isA<ViewData<List<ActivityItem>>>());
      await refresh;

      expect(ids(viewModel), <String>['act_6', 'act_5', 'act_4']);
      expect(viewModel.stale.value, isTrue);

      trading.onActivity = (cursor) => Ok<ActivityPage>(page(cursor));
      await viewModel.reload();
      expect(viewModel.stale.value, isFalse);
    });

    test('starts again from the first page', () async {
      final viewModel = await ready();
      await viewModel.loadMore();
      expect(ids(viewModel), hasLength(6));

      await viewModel.reload();
      expect(trading.activityCalls, <String?>[null, 'page-2', null]);
      expect(ids(viewModel), <String>['act_6', 'act_5', 'act_4']);
      expect(viewModel.hasMore.value, isTrue);
    });

    test('with nothing on screen, a failure shows the error', () async {
      trading.onActivity = (_) => const Err<ActivityPage>(NetworkFailure());
      final viewModel = await ready();
      await viewModel.reload();

      expect(viewModel.state.value, isA<ViewFailure<List<ActivityItem>>>());
      expect(viewModel.stale.value, isFalse);
    });

    test('Retry after a stale refresh clears the notice', () async {
      final viewModel = await ready();
      trading.onActivity = (_) => const Err<ActivityPage>(NetworkFailure());
      await viewModel.reload();
      await viewModel.load();

      expect(viewModel.state.value, isA<ViewFailure<List<ActivityItem>>>());
      expect(viewModel.stale.value, isFalse);
    });
  });
}

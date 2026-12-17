import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/formatters.dart';
import 'package:foresight/app/widgets/failure_note.dart';
import 'package:foresight/app/widgets/practice_disclaimer.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/practice.dart';
import 'package:foresight/data/repositories/market_repository.dart';
import 'package:foresight/data/repositories/trading_repository.dart';
import 'package:foresight/modules/activity/activity_binding.dart';
import 'package:foresight/modules/activity/activity_view.dart';
import 'package:foresight/modules/activity/activity_view_model.dart';
import 'package:get/get.dart';

import '../../helpers/fake_market_repository.dart';
import '../../helpers/fake_trading_repository.dart';
import '../../helpers/screen_harness.dart';
import '../market_detail/market_detail_view_model_test.dart' show detail;
import 'activity_view_model_test.dart' show history, page;

void main() {
  late FakeTradingRepository trading;
  late FakeMarketRepository markets;

  setUp(() {
    trading = FakeTradingRepository()
      ..onActivity = ((_) => Ok<ActivityPage>(ActivityPage(items: history())));
    markets = FakeMarketRepository()
      ..onDetail = ((_) => Ok<MarketDetail>(detail()));
  });

  tearDown(Get.reset);

  Future<ActivityViewModel> open(
    WidgetTester tester, {
    double textScale = 1,
  }) async {
    final viewModel = Get.put<ActivityViewModel>(
      ActivityViewModel(trading: trading, markets: markets),
    );
    await pumpScreen(tester, const ActivityView(), textScale: textScale);
    await tester.pump();
    return viewModel;
  }

  Future<void> reveal(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(
      finder,
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump();
  }

  for (final scale in <double>[1, 2]) {
    testWidgets('the history by day at ${scale}x text', (tester) async {
      await open(tester, textScale: scale);
      final items = history();

      for (final text in <String>[
        'Statements',
        'Statements come with real-money trading.',
        Formatters.date(items[0].occurredAt),
        'Sold No',
        '40 shares at 74',
        Formatters.time(items[0].occurredAt),
        '▲ 29.60 points',
        Formatters.date(items[1].occurredAt),
        'Bought Yes',
        '100 shares at 42',
        '▼ 42 points',
        'Bought No',
        '1 share at 43',
        '▼ 0.43 points',
        Formatters.date(items[3].occurredAt),
        'Yes · 50 shares',
        '▲ 50 points',
        'No · 1 share',
        '▲ 1 point',
        'Starting points',
        '▲ 10,000 points',
      ]) {
        await reveal(tester, find.text(text));
        expect(find.text(text), findsOneWidget, reason: text);
      }
      await reveal(tester, find.byType(PracticeDisclaimer));
      expect(find.text('Load more'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('meets the guidelines; an item reads out as one', (tester) async {
    final handle = tester.ensureSemantics();
    await open(tester);

    expect(find.text(detail().market.title), findsWidgets);
    expect(
      tester.getSemantics(find.text('Sold No')),
      isSemantics(
        label:
            'Sold No\n${detail().market.title}\n40 shares at 74\n'
            '${Formatters.time(history().first.occurredAt)}\n'
            'Up 29.60 points',
      ),
    );
    await expectAccessibleScreen(tester);
    handle.dispose();
  });

  testWidgets('Load more adds the next page', (tester) async {
    trading.onActivity = (cursor) => Ok<ActivityPage>(page(cursor));
    await open(tester);

    await reveal(tester, find.text('Load more'));
    trading.holdActivity = true;
    await tester.tap(find.text('Load more'));
    await tester.pump();
    expect(find.text('Loading'), findsOneWidget);

    trading.heldActivity.single.complete(Ok<ActivityPage>(page('page-2')));
    await tester.pump();
    await tester.pump();
    expect(find.text('Load more'), findsNothing);
    await reveal(tester, find.text('Starting points'));
  });

  testWidgets('a failed Load more says why and can be tried again', (
    tester,
  ) async {
    trading.onActivity = (cursor) => cursor == null
        ? Ok<ActivityPage>(page(cursor))
        : const Err<ActivityPage>(NetworkFailure());
    await open(tester);

    await reveal(tester, find.text('Load more'));
    await tester.tap(find.text('Load more'));
    await tester.pump();
    await tester.pump();

    await reveal(tester, find.byType(FailureNote));
    expect(find.text('Load more'), findsOneWidget);
  });

  testWidgets('no activity says so', (tester) async {
    trading.onActivity = (_) =>
        const Ok<ActivityPage>(ActivityPage(items: <ActivityItem>[]));
    await open(tester, textScale: 2);

    expect(find.text('No activity yet.'), findsOneWidget);
  });

  testWidgets('a failed load shows the error, and Retry loads', (tester) async {
    trading.onActivity = (_) => const Err<ActivityPage>(NetworkFailure());
    await open(tester);

    trading.onActivity = (_) =>
        Ok<ActivityPage>(ActivityPage(items: history()));
    await tester.tap(find.text('Try again'));
    await tester.pump();
    await tester.pump();

    expect(find.text('Statements'), findsOneWidget);
  });

  for (final scale in <double>[1, 2]) {
    testWidgets('a failed pull to refresh keeps the history at ${scale}x', (
      tester,
    ) async {
      await open(tester, textScale: scale);
      trading.onActivity = (_) => const Err<ActivityPage>(NetworkFailure());
      await tester.fling(
        find.byType(Scrollable).first,
        const Offset(0, 400),
        1000,
      );
      await tester.pumpAndSettle();

      expect(find.text('This may be out of date.'), findsOneWidget);
      expect(find.text('Statements'), findsOneWidget);
      expect(trading.activityCalls, hasLength(2));
      expect(tester.takeException(), isNull);

      trading.onActivity = (_) =>
          Ok<ActivityPage>(ActivityPage(items: history()));
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('This may be out of date.'), findsNothing);
      expect(trading.activityCalls, hasLength(3));
    });
  }

  testWidgets('a spinner while loading', (tester) async {
    trading.holdActivity = true;
    await open(tester);

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  test('ActivityBinding registers the view model', () {
    Get
      ..put<TradingRepository>(trading)
      ..put<MarketRepository>(markets);
    ActivityBinding().dependencies();

    expect(Get.find<ActivityViewModel>().hasMore.value, isFalse);
  });
}

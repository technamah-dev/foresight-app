import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/formatters.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/app/widgets/practice_disclaimer.dart';
import 'package:foresight/app/widgets/stale_data_banner.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/services/analytics_service.dart';
import 'package:foresight/core/services/dialog_service.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/practice.dart';
import 'package:foresight/data/repositories/market_repository.dart';
import 'package:foresight/data/repositories/trading_repository.dart';
import 'package:foresight/modules/position/position_binding.dart';
import 'package:foresight/modules/position/position_view.dart';
import 'package:foresight/modules/position/position_view_model.dart';
import 'package:get/get.dart';

import '../../helpers/fake_dialog_service.dart';
import '../../helpers/fake_market_repository.dart';
import '../../helpers/fake_navigation_service.dart';
import '../../helpers/fake_trading_repository.dart';
import '../../helpers/recording_analytics_service.dart';
import '../../helpers/screen_harness.dart';
import '../market_detail/market_detail_view_model_test.dart'
    show detail, ticker;
import '../trade_sheet/trade_sheet_view_model_test.dart' show CountingKeys;
import 'position_view_model_test.dart' show position;

void main() {
  late FakeTradingRepository trading;
  late FakeMarketRepository markets;
  late FakeNavigationService navigation;
  late FakeDialogService dialog;

  setUp(() {
    trading = FakeTradingRepository()
      ..onPosition = ((_) => Ok<PracticePosition?>(position()));
    markets = FakeMarketRepository()
      ..onDetail = ((_) => Ok<MarketDetail>(detail()));
    navigation = FakeNavigationService();
    dialog = FakeDialogService();
  });

  tearDown(Get.reset);

  /// Closes the page's view model before the test ends: its refresh timer
  /// would otherwise outlive the widget tree.
  void pageTest(String description, WidgetTesterCallback body) =>
      testWidgets(description, (tester) async {
        await body(tester);
        if (Get.isRegistered<PositionViewModel>()) {
          Get.find<PositionViewModel>().onClose();
        }
      });

  Future<PositionViewModel> open(
    WidgetTester tester, {
    double textScale = 1,
    String? id = ticker,
  }) async {
    final viewModel = Get.put<PositionViewModel>(
      PositionViewModel(
        ticker: id,
        trading: trading,
        markets: markets,
        navigation: navigation,
        dialog: dialog,
        analytics: RecordingAnalyticsService(),
        keys: CountingKeys(),
      ),
    );
    await pumpScreen(tester, const PositionView(), textScale: textScale);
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

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await reveal(tester, finder);
    await tester.tap(finder);
    await tester.pump();
  }

  /// Checks each text in turn, scrolling down to it.
  Future<void> expectTexts(WidgetTester tester, List<String> texts) async {
    for (final text in texts) {
      await reveal(tester, find.text(text));
      expect(find.text(text), findsOneWidget, reason: text);
    }
    await reveal(tester, find.text('Powered by Kalshi Research'));
    expect(find.text('Powered by Kalshi Research'), findsOneWidget);
    await reveal(tester, find.byType(PracticeDisclaimer));
    expect(tester.takeException(), isNull);
  }

  for (final scale in <double>[1, 2]) {
    pageTest('an open position at ${scale}x text', (tester) async {
      await open(tester, textScale: scale);

      await expectTexts(tester, <String>[
        'Position',
        'Will the sample index close above 100?',
        'Side',
        'Yes',
        'Shares',
        '100',
        'Average price per share',
        '42',
        'Current price per share',
        '43',
        'Current value',
        '43 points',
        'Profit or loss',
        '▲ 1 point',
        'Max payout',
        '100 points',
        'Opened',
        Formatters.date(position().openedAt),
        'Sell early',
        'Buy more',
      ]);
    });

    pageTest('Sell early, then the sale at ${scale}x text', (tester) async {
      await open(tester, textScale: scale);
      await tap(tester, find.text('Sell early'));
      await tester.pump();

      expect(dialog.confirms.single.titleKey, 'position.sell_title');
      await expectTexts(tester, <String>[
        'Position sold',
        'Will the sample index close above 100?',
        'Profit or loss',
        '▲ 1 point',
        'Points received',
        '43 points',
        'Shares sold',
        '100',
        'Sale price per share',
        '43',
        'Fee',
        '0 points',
        'Sold',
        Formatters.dateTime(DateTime.utc(2026, 12, 11, 10, 5)),
        'Done',
      ]);
      // The check ends at the foot of the page, below Done: scroll back up.
      await tester.scrollUntilVisible(
        find.text('Done'),
        -120,
        scrollable: find.byType(Scrollable).first,
      );
      await tap(tester, find.text('Done'));
      expect(navigation.calls.last.method, 'back');
    });
  }

  pageTest('meets the guidelines, open and sold', (tester) async {
    await open(tester);
    await expectAccessibleScreen(tester);

    await tap(tester, find.text('Sell early'));
    await tester.pump();
    expect(find.text('Position sold'), findsOneWidget);
    await expectAccessibleScreen(tester);
  });

  pageTest('the profit or loss reads out in words', (tester) async {
    final handle = tester.ensureSemantics();
    await open(tester);

    expect(find.bySemanticsLabel('Profit or loss\nUp 1 point'), findsOneWidget);
    handle.dispose();
  });

  pageTest('a refused sale says why', (tester) async {
    trading.onClose = (_) =>
        const Err<ClosedPosition>(TradeRejectedFailure.noLiquidity());
    await open(tester);
    await tap(tester, find.text('Sell early'));
    await tester.pump();

    await reveal(
      tester,
      find.text(
        'Nobody is offering that side right now. Please try again soon.',
      ),
    );
    expect(find.text('Sell early'), findsOneWidget);
  });

  pageTest('while selling, the button spins and Buy more is off', (
    tester,
  ) async {
    trading.holdClose = true;
    await open(tester);
    await tap(tester, find.text('Sell early'));
    await tester.pump();

    await reveal(tester, find.text('Buy more'));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(
      tester
          .widget<OutlinedButton>(
            find.widgetWithText(OutlinedButton, 'Buy more'),
          )
          .onPressed,
      isNull,
    );
  });

  pageTest('Buy more opens the trade sheet on the same side', (tester) async {
    await open(tester);
    await tap(tester, find.text('Buy more'));

    expect(navigation.calls.first, (
      method: 'toNamed',
      route: Routes.tradeSheetOf(ticker),
      arguments: MarketSide.yes,
    ));
  });

  pageTest('a failed refresh shows the stale banner; Retry reads again', (
    tester,
  ) async {
    final viewModel = await open(tester);
    trading.onPosition = (_) => const Err<PracticePosition?>(NetworkFailure());
    await viewModel.reload();
    await tester.pump();

    expect(find.byType(StaleDataBanner), findsOneWidget);
    trading.onPosition = (_) => Ok<PracticePosition?>(position());
    await tester.tap(find.text('Try again'));
    await tester.pump();

    expect(find.byType(StaleDataBanner), findsNothing);
    expect(trading.positionCalls, hasLength(3));
  });

  pageTest('pull to refresh reads the position again', (tester) async {
    await open(tester);
    await tester.fling(find.byType(ListView), const Offset(0, 300), 1000);
    await tester.pumpAndSettle();

    expect(trading.positionCalls, hasLength(2));
  });

  pageTest('no position: says so and leads to the market', (tester) async {
    trading.onPosition = (_) => const Ok<PracticePosition?>(null);
    await open(tester, textScale: 2);

    expect(find.text('No position'), findsOneWidget);
    expect(
      find.text("You don't hold a position in this market."),
      findsOneWidget,
    );
    await tap(tester, find.text('View market'));
    expect(navigation.calls.last, (
      method: 'offNamed',
      route: Routes.marketDetailOf(ticker),
      arguments: null,
    ));
  });

  pageTest('a closed position says so and leads to the market', (tester) async {
    trading.onPosition = (_) =>
        Ok<PracticePosition?>(position(status: PositionStatus.closed));
    await open(tester);

    await expectTexts(tester, <String>[
      'You sold this position early.',
      'Profit or loss',
      '▲ 1 point',
      'View market',
    ]);
    expect(find.text('Sell early'), findsNothing);
    expect(find.text('Current value'), findsNothing);
    await tap(tester, find.text('View market'));
    expect(navigation.calls.last.route, Routes.marketDetailOf(ticker));
  });

  pageTest('an unknown ticker says not found and leads to Markets', (
    tester,
  ) async {
    await open(tester, id: null);

    expect(find.text('Market not found'), findsOneWidget);
    await tap(tester, find.text('Browse markets'));
    expect(navigation.calls.last, (
      method: 'offAllNamed',
      route: Routes.markets,
      arguments: null,
    ));
  });

  pageTest('a failed load shows the error, and Retry loads', (tester) async {
    trading.onPosition = (_) => const Err<PracticePosition?>(NetworkFailure());
    await open(tester);

    expect(find.text('Try again'), findsOneWidget);
    trading.onPosition = (_) => Ok<PracticePosition?>(position());
    await tester.tap(find.text('Try again'));
    await tester.pump();

    expect(find.text('Sell early'), findsOneWidget);
  });

  pageTest('a spinner while loading', (tester) async {
    trading.holdPosition = true;
    await open(tester);

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  group('PositionBinding', () {
    Future<PositionViewModel> bind(WidgetTester tester, String route) async {
      Get
        ..put<TradingRepository>(trading)
        ..put<MarketRepository>(markets)
        ..put<NavigationService>(navigation)
        ..put<DialogService>(dialog)
        ..put<AnalyticsService>(RecordingAnalyticsService());
      await tester.pumpWidget(
        GetMaterialApp(
          initialRoute: '/',
          getPages: <GetPage<dynamic>>[
            GetPage<dynamic>(name: '/', page: () => const SizedBox()),
            GetPage<dynamic>(
              name: Routes.position,
              page: () => const SizedBox(),
              binding: PositionBinding(),
            ),
          ],
        ),
      );
      unawaited(Get.toNamed<Object?>(route));
      await tester.pumpAndSettle();
      final viewModel = Get.find<PositionViewModel>();
      await tester.pump();
      return viewModel;
    }

    pageTest('reads the ticker', (tester) async {
      final viewModel = await bind(tester, Routes.positionOf(ticker));

      await viewModel.load();
      expect(trading.positionCalls.last, ticker);
    });

    pageTest('a bad ticker sends nothing', (tester) async {
      final viewModel = await bind(tester, Routes.positionOf('bad ticker'));

      await viewModel.load();
      expect(trading.positionCalls, isEmpty);
    });
  });
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/app/widgets/practice_disclaimer.dart';
import 'package:foresight/app/widgets/stale_data_banner.dart';
import 'package:foresight/app/widgets/trade_summary.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/services/analytics_service.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/orderbook.dart';
import 'package:foresight/data/models/points.dart';
import 'package:foresight/data/models/practice.dart';
import 'package:foresight/data/models/price.dart';
import 'package:foresight/data/repositories/market_repository.dart';
import 'package:foresight/data/repositories/trading_repository.dart';
import 'package:foresight/modules/trade_sheet/trade_sheet_binding.dart';
import 'package:foresight/modules/trade_sheet/trade_sheet_view.dart';
import 'package:foresight/modules/trade_sheet/trade_sheet_view_model.dart';
import 'package:get/get.dart';

import '../../helpers/fake_market_repository.dart';
import '../../helpers/fake_navigation_service.dart';
import '../../helpers/fake_trading_repository.dart';
import '../../helpers/recording_analytics_service.dart';
import '../../helpers/screen_harness.dart';
import '../market_detail/market_detail_view_model_test.dart'
    show detail, ticker;
import 'trade_sheet_view_model_test.dart' show CountingKeys, book;

void main() {
  late FakeMarketRepository markets;
  late FakeTradingRepository trading;
  late FakeNavigationService navigation;

  setUp(() {
    markets = FakeMarketRepository()
      ..onDetail = ((_) => Ok<MarketDetail>(detail()))
      ..onOrderbook = ((_) =>
          Ok<Orderbook>(book(yesAsk: Price(4300), noAsk: Price(5900))));
    trading = FakeTradingRepository();
    navigation = FakeNavigationService();
  });

  tearDown(Get.reset);

  /// Closes the sheet's view model before the test ends: its ask refresh
  /// timer would otherwise outlive the widget tree.
  void sheetTest(String description, WidgetTesterCallback body) =>
      testWidgets(description, (tester) async {
        await body(tester);
        if (Get.isRegistered<TradeSheetViewModel>()) {
          Get.find<TradeSheetViewModel>().onClose();
        }
      });

  Future<TradeSheetViewModel> open(
    WidgetTester tester, {
    double textScale = 1,
    String? id = ticker,
    MarketSide side = MarketSide.yes,
  }) async {
    final viewModel = Get.put<TradeSheetViewModel>(
      TradeSheetViewModel(
        ticker: id,
        side: side,
        markets: markets,
        trading: trading,
        navigation: navigation,
        analytics: RecordingAnalyticsService(),
        keys: CountingKeys(),
      ),
    );
    await pumpScreen(tester, const TradeSheetView(), textScale: textScale);
    await tester.pump();
    return viewModel;
  }

  /// The sheet's own list: the amount field has a Scrollable of its own.
  final list = find
      .descendant(of: find.byType(ListView), matching: find.byType(Scrollable))
      .first;

  /// Scrolls the sheet from its top down until [finder] is on screen.
  Future<void> reveal(WidgetTester tester, Finder finder) async {
    await tester.drag(list, const Offset(0, 5000));
    await tester.pump();
    await tester.scrollUntilVisible(finder, 120, scrollable: list);
    await tester.pump();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await reveal(tester, finder);
    await tester.tap(finder);
    await tester.pump();
  }

  FilledButton confirmButton(WidgetTester tester, String label) =>
      tester.widget<FilledButton>(find.widgetWithText(FilledButton, label));

  for (final scale in <double>[1, 2]) {
    sheetTest('the whole sheet at ${scale}x text', (tester) async {
      await open(tester, textScale: scale);

      expect(confirmButton(tester, 'Buy Yes').onPressed, isNull);
      for (final finder in <Finder>[
        find.text('Will the sample index close above 100?'),
        find.text('Your forecast'),
        find.text('Price per share'),
        find.text('Yes 43'),
        find.text('Balance: 10,000 points'),
        find.text('Amount'),
        find.text('10 points'),
        find.text('500 points'),
        find.byType(PracticeDisclaimer),
      ]) {
        await reveal(tester, finder);
        expect(finder, findsOneWidget);
      }

      await tap(tester, find.text('50 points'));
      expect(find.byType(TradeSummary), findsOneWidget);
      await reveal(tester, find.text('116'));
      expect(find.text('116'), findsOneWidget);
      expect(confirmButton(tester, 'Buy Yes').onPressed, isNotNull);
      expect(tester.takeException(), isNull);
    });
  }

  sheetTest('meets the tap target, label and contrast guidelines', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, find.text('100 points'));
    // Let the button finish turning on before the screenshot.
    await tester.pump(const Duration(seconds: 1));

    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    await reveal(tester, find.byType(PracticeDisclaimer));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
  });

  sheetTest('typing an amount shows the estimate; a quick amount fills '
      'the field', (tester) async {
    final viewModel = await open(tester);

    await tester.enterText(find.byType(TextField), '25');
    await tester.pump();
    expect(viewModel.amount, Points.whole(25));
    await reveal(tester, find.text('58'));
    expect(find.text('58'), findsOneWidget);

    await tap(tester, find.text('10 points'));
    await reveal(tester, find.byType(TextField));
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller?.text,
      '10',
    );
  });

  sheetTest('switching side changes the price and the button', (tester) async {
    final viewModel = await open(tester);

    await tester.tap(find.text('No'));
    await tester.pump();

    expect(viewModel.side.value, MarketSide.no);
    expect(find.text('No 59'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Buy No'), findsOneWidget);
  });

  sheetTest('a block says why Confirm is off', (tester) async {
    trading.onPortfolio = () =>
        Ok<Portfolio>(samplePortfolio(balance: Points.whole(40)));
    await open(tester);

    await tap(tester, find.text('50 points'));

    await reveal(tester, find.text("That's more than your balance."));
    expect(find.text("That's more than your balance."), findsOneWidget);
    expect(confirmButton(tester, 'Buy Yes').onPressed, isNull);
  });

  sheetTest('confirming opens the order result', (tester) async {
    await open(tester);
    await tap(tester, find.text('50 points'));

    await tester.tap(find.text('Buy Yes'));
    await tester.pump();

    expect(navigation.calls.single.route, Routes.orderResult);
    expect(trading.orderCalls.single.request.amount, Points.whole(50));
  });

  sheetTest('while sending, the button spins and inputs are off', (
    tester,
  ) async {
    trading.holdOrder = true;
    await open(tester);
    await tap(tester, find.text('50 points'));

    await tester.tap(find.text('Buy Yes'));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await reveal(tester, find.byType(TextField));
    expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);
    await reveal(tester, find.byType(SegmentedButton<MarketSide>));
    expect(
      tester
          .widget<SegmentedButton<MarketSide>>(
            find.byType(SegmentedButton<MarketSide>),
          )
          .onSelectionChanged,
      isNull,
    );
    await reveal(tester, find.byType(ActionChip).first);
    expect(
      tester.widget<ActionChip>(find.byType(ActionChip).first).onPressed,
      isNull,
    );
    trading.heldOrders.single.complete(const Err<OrderFill>(NetworkFailure()));
    await tester.pump();
  });

  sheetTest('a server error shows its message', (tester) async {
    trading.onOrder = (_) =>
        const Err<OrderFill>(TradeRejectedFailure.noLiquidity());
    await open(tester);
    await tap(tester, find.text('50 points'));

    await tester.tap(find.text('Buy Yes'));
    await tester.pump();

    const message =
        'Nobody is offering that side right now. Please try again soon.';
    await reveal(tester, find.text(message));
    expect(find.text(message), findsOneWidget);
  });

  sheetTest('a stale ask shows the banner, and Retry reads it again', (
    tester,
  ) async {
    final viewModel = await open(tester);
    markets.onOrderbook = (_) => const Err<Orderbook>(NetworkFailure());
    await viewModel.refreshAsk();
    await tester.pump();

    expect(find.byType(StaleDataBanner), findsOneWidget);
    markets.onOrderbook = (_) => Ok<Orderbook>(book(yesAsk: Price(4400)));
    await tester.tap(find.text('Try again'));
    await tester.pump();

    expect(find.byType(StaleDataBanner), findsNothing);
    expect(find.text('Yes 44'), findsOneWidget);
  });

  sheetTest('a side with no price says so', (tester) async {
    markets.onOrderbook = (_) => Ok<Orderbook>(book(yesAsk: Price(4300)));
    await open(tester, side: MarketSide.no);

    expect(find.text('No –'), findsOneWidget);
    await reveal(tester, find.text('Nobody is offering this side right now.'));
    expect(
      find.text('Nobody is offering this side right now.'),
      findsOneWidget,
    );
  });

  sheetTest('an unknown ticker says not found and leads to Markets', (
    tester,
  ) async {
    await open(tester, id: null);

    expect(find.text('Market not found'), findsOneWidget);
    await tester.tap(find.text('Browse markets'));
    await tester.pump();

    expect(navigation.calls.last.method, 'offAllNamed');
    expect(navigation.calls.last.route, Routes.markets);
  });

  sheetTest('a failed load shows the error, and Retry loads', (tester) async {
    markets.onDetail = (_) => const Err<MarketDetail>(NetworkFailure());
    await open(tester);

    expect(find.text('Try again'), findsOneWidget);
    markets.onDetail = (_) => Ok<MarketDetail>(detail());
    await tester.tap(find.text('Try again'));
    await tester.pump();

    expect(find.text('Will the sample index close above 100?'), findsOneWidget);
  });

  sheetTest('shows a spinner while the market loads', (tester) async {
    markets.holdDetail = true;
    await open(tester);

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);
  });

  group('TradeSheetBinding', () {
    Future<TradeSheetViewModel> bind(
      WidgetTester tester,
      String route, {
      Object? arguments,
    }) async {
      Get
        ..put<MarketRepository>(markets)
        ..put<TradingRepository>(trading)
        ..put<NavigationService>(navigation)
        ..put<AnalyticsService>(RecordingAnalyticsService());
      await tester.pumpWidget(
        GetMaterialApp(
          initialRoute: '/',
          getPages: <GetPage<dynamic>>[
            GetPage<dynamic>(name: '/', page: () => const SizedBox()),
            GetPage<dynamic>(
              name: Routes.tradeSheet,
              page: () => const SizedBox(),
              binding: TradeSheetBinding(),
            ),
          ],
        ),
      );
      unawaited(Get.toNamed<Object?>(route, arguments: arguments));
      await tester.pumpAndSettle();
      final viewModel = Get.find<TradeSheetViewModel>();
      await tester.pump();
      return viewModel;
    }

    sheetTest('reads the ticker and the side', (tester) async {
      final viewModel = await bind(
        tester,
        Routes.tradeSheetOf(ticker),
        arguments: MarketSide.no,
      );

      expect(viewModel.side.value, MarketSide.no);
      await viewModel.load();
      expect(markets.detailCalls.last.$1, ticker);
    });

    sheetTest('Yes by default; a bad ticker sends nothing', (tester) async {
      final viewModel = await bind(tester, Routes.tradeSheetOf('bad ticker'));

      expect(viewModel.side.value, MarketSide.yes);
      await viewModel.load();
      expect(markets.detailCalls, isEmpty);
    });
  });
}

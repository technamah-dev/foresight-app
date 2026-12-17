import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/app/widgets/practice_disclaimer.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/practice.dart';
import 'package:foresight/data/repositories/market_repository.dart';
import 'package:foresight/data/repositories/trading_repository.dart';
import 'package:foresight/modules/payout/payout_binding.dart';
import 'package:foresight/modules/payout/payout_view.dart';
import 'package:foresight/modules/payout/payout_view_model.dart';
import 'package:get/get.dart';

import '../../helpers/fake_market_repository.dart';
import '../../helpers/fake_navigation_service.dart';
import '../../helpers/fake_trading_repository.dart';
import '../../helpers/screen_harness.dart';
import '../market_detail/market_detail_view_model_test.dart'
    show detail, ticker;
import 'payout_view_model_test.dart' show settled;

void main() {
  late FakeTradingRepository trading;
  late FakeMarketRepository markets;
  late FakeNavigationService navigation;

  setUp(() {
    trading = FakeTradingRepository()
      ..onPosition = ((_) => Ok<PracticePosition?>(settled()));
    markets = FakeMarketRepository()
      ..onDetail = ((_) => Ok<MarketDetail>(detail()));
    navigation = FakeNavigationService();
  });

  tearDown(Get.reset);

  Future<void> open(
    WidgetTester tester, {
    double textScale = 1,
    String? id = ticker,
  }) async {
    Get.put<PayoutViewModel>(
      PayoutViewModel(
        ticker: id,
        trading: trading,
        markets: markets,
        navigation: navigation,
      ),
    );
    await pumpScreen(tester, const PayoutView(), textScale: textScale);
    await tester.pump();
  }

  Future<void> reveal(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(
      finder,
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump();
  }

  Future<void> expectTexts(WidgetTester tester, List<String> texts) async {
    for (final text in texts) {
      await reveal(tester, find.text(text));
      expect(find.text(text), findsOneWidget, reason: text);
    }
    await reveal(tester, find.byType(PracticeDisclaimer));
    expect(tester.takeException(), isNull);
  }

  for (final scale in <double>[1, 2]) {
    testWidgets('a forecast that was right at ${scale}x text', (tester) async {
      await open(tester, textScale: scale);
      expect(find.widgetWithText(AppBar, 'Payout'), findsOneWidget);

      await expectTexts(tester, <String>[
        'Resolved Yes',
        'Will the sample index close above 100?',
        'Your Yes forecast was right.',
        'Result',
        'Side',
        'Shares',
        '100',
        '100 points',
        'Cost',
        '42 points',
        'Profit or loss',
        '▲ 58 points',
        'Done',
      ]);
    });
  }

  testWidgets('a forecast that was not right', (tester) async {
    trading.onPosition = (_) =>
        Ok<PracticePosition?>(settled(side: MarketSide.no));
    await open(tester);

    await expectTexts(tester, <String>[
      'Your No forecast was not right this time.',
      '0 points',
      '▼ 42 points',
    ]);
  });

  testWidgets('meets the guidelines; the P/L reads out in words', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await open(tester);

    expect(
      find.bySemanticsLabel('Profit or loss\nUp 58 points'),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('Payout\n100 points'), findsOneWidget);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    handle.dispose();
  });

  testWidgets('Done goes back', (tester) async {
    await open(tester);
    await reveal(tester, find.text('Done'));
    await tester.tap(find.text('Done'));

    expect(navigation.calls.single.method, 'back');
  });

  testWidgets('no position: says so and leads to the market', (tester) async {
    trading.onPosition = (_) => const Ok<PracticePosition?>(null);
    await open(tester, textScale: 2);

    expect(find.text('No position'), findsOneWidget);
    await tester.tap(find.text('View market'));
    expect(navigation.calls.last.route, Routes.marketDetailOf(ticker));
  });

  testWidgets('an unknown ticker says not found and leads to Markets', (
    tester,
  ) async {
    await open(tester, id: null);

    expect(find.text('Market not found'), findsOneWidget);
    await tester.tap(find.text('Browse markets'));
    expect(navigation.calls.last.route, Routes.markets);
  });

  testWidgets('a failed load shows the error, and Retry loads', (tester) async {
    trading.onPosition = (_) => const Err<PracticePosition?>(NetworkFailure());
    await open(tester);

    trading.onPosition = (_) => Ok<PracticePosition?>(settled());
    await tester.tap(find.text('Try again'));
    await tester.pump();
    await tester.pump();

    expect(find.text('Resolved Yes'), findsOneWidget);
  });

  testWidgets('a spinner while loading', (tester) async {
    trading.holdPosition = true;
    await open(tester);

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  group('PayoutBinding', () {
    Future<PayoutViewModel> bind(WidgetTester tester, String route) async {
      Get
        ..put<TradingRepository>(trading)
        ..put<MarketRepository>(markets)
        ..put<NavigationService>(navigation);
      await tester.pumpWidget(
        GetMaterialApp(
          initialRoute: '/',
          getPages: <GetPage<dynamic>>[
            GetPage<dynamic>(name: '/', page: () => const SizedBox()),
            GetPage<dynamic>(
              name: Routes.payout,
              page: () => const SizedBox(),
              binding: PayoutBinding(),
            ),
          ],
        ),
      );
      unawaited(Get.toNamed<Object?>(route));
      await tester.pumpAndSettle();
      return Get.find<PayoutViewModel>();
    }

    testWidgets('reads the ticker', (tester) async {
      final viewModel = await bind(tester, Routes.payoutOf(ticker));

      await viewModel.load();
      expect(trading.positionCalls.last, ticker);
    });

    testWidgets('a bad ticker sends nothing', (tester) async {
      final viewModel = await bind(tester, Routes.payoutOf('bad ticker'));

      await viewModel.load();
      expect(trading.positionCalls, isEmpty);
    });
  });
}

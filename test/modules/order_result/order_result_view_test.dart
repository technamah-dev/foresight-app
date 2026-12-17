import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/formatters.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/app/widgets/practice_disclaimer.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/points.dart';
import 'package:foresight/data/models/practice.dart';
import 'package:foresight/data/repositories/market_repository.dart';
import 'package:foresight/modules/order_result/order_result_binding.dart';
import 'package:foresight/modules/order_result/order_result_view.dart';
import 'package:foresight/modules/order_result/order_result_view_model.dart';
import 'package:get/get.dart';

import '../../helpers/fake_market_repository.dart';
import '../../helpers/fake_navigation_service.dart';
import '../../helpers/fake_trading_repository.dart';
import '../../helpers/screen_harness.dart';
import '../market_detail/market_detail_view_model_test.dart'
    show detail, ticker;
import 'order_result_view_model_test.dart' show fill;

void main() {
  late FakeMarketRepository markets;
  late FakeNavigationService navigation;

  setUp(() {
    markets = FakeMarketRepository()
      ..onDetail = ((_) => Ok<MarketDetail>(detail()));
    navigation = FakeNavigationService();
  });

  tearDown(Get.reset);

  Future<void> open(
    WidgetTester tester, {
    double textScale = 1,
    OrderFill? fill,
  }) async {
    Get.put<OrderResultViewModel>(
      OrderResultViewModel(
        fill: fill,
        markets: markets,
        navigation: navigation,
      ),
    );
    await pumpScreen(tester, const OrderResultView(), textScale: textScale);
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

  for (final scale in <double>[1, 2]) {
    testWidgets('the fill at ${scale}x text', (tester) async {
      await open(tester, textScale: scale, fill: fill);

      for (final text in <String>[
        'Order filled',
        'You bought 116 Yes shares',
        'Will the sample index close above 100?',
        'Side',
        'Yes',
        'Shares',
        '116',
        'Average price per share',
        '43',
        'Cost',
        '49.88 points',
        'Max payout',
        '116 points',
        'Fee',
        '0 points',
        'Filled',
        Formatters.dateTime(fill.filledAt),
        'View position',
        'Done',
      ]) {
        await reveal(tester, find.text(text));
        expect(find.text(text), findsOneWidget, reason: text);
      }
      await reveal(tester, find.byType(PracticeDisclaimer));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('meets the tap target, label and contrast guidelines', (
    tester,
  ) async {
    await open(tester, fill: fill);

    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
  });

  testWidgets('each row reads out as one label and value', (tester) async {
    final handle = tester.ensureSemantics();
    await open(tester, fill: fill);

    expect(find.bySemanticsLabel('Cost\n49.88 points'), findsOneWidget);
    expect(find.bySemanticsLabel('Side\nYes'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('one No share; the ticker while the title is unknown', (
    tester,
  ) async {
    markets.onDetail = (_) => const Err<MarketDetail>(NetworkFailure());
    await open(
      tester,
      fill: sampleFill(
        OrderRequest(ticker: ticker, side: MarketSide.no, amount: Points(43)),
      ),
    );

    expect(find.text('You bought 1 No share'), findsOneWidget);
    expect(find.text(ticker), findsOneWidget);
  });

  testWidgets('View position and Done', (tester) async {
    await open(tester, fill: fill);

    await reveal(tester, find.text('View position'));
    await tester.tap(find.text('View position'));
    await reveal(tester, find.text('Done'));
    await tester.tap(find.text('Done'));
    await tester.pump();

    expect(navigation.calls, <NavigationCall>[
      (method: 'backTo', route: Routes.positionOf(ticker), arguments: null),
      (method: 'offNamed', route: Routes.positionOf(ticker), arguments: null),
      (method: 'back', route: null, arguments: null),
    ]);
  });

  testWidgets('without a fill: a spinner while it goes to the portfolio', (
    tester,
  ) async {
    await open(tester);

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(navigation.calls.last.route, Routes.portfolio);
  });

  group('OrderResultBinding', () {
    Future<OrderResultViewModel> bind(
      WidgetTester tester, {
      Object? arguments,
    }) async {
      Get
        ..put<MarketRepository>(markets)
        ..put<NavigationService>(navigation);
      await tester.pumpWidget(
        GetMaterialApp(
          initialRoute: '/',
          getPages: <GetPage<dynamic>>[
            GetPage<dynamic>(name: '/', page: () => const SizedBox()),
            GetPage<dynamic>(
              name: Routes.orderResult,
              page: () => const SizedBox(),
              binding: OrderResultBinding(),
            ),
          ],
        ),
      );
      unawaited(Get.toNamed<Object?>(Routes.orderResult, arguments: arguments));
      await tester.pumpAndSettle();
      return Get.find<OrderResultViewModel>();
    }

    testWidgets('reads the fill from the arguments', (tester) async {
      final viewModel = await bind(tester, arguments: fill);

      expect(viewModel.fill, same(fill));
    });

    testWidgets('anything else is no fill', (tester) async {
      final viewModel = await bind(tester, arguments: 'a link');

      expect(viewModel.fill, isNull);
    });
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/widgets/state_views.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/security/biometric_service.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/modules/real_money/order/real_money_order_view.dart';
import 'package:foresight/modules/real_money/order/real_money_order_view_model.dart';
import 'package:get/get.dart';

import '../../../app/widgets/market_test_data.dart';
import '../../../helpers/fake_biometric_service.dart';
import '../../../helpers/fake_dialog_service.dart';
import '../../../helpers/fake_market_repository.dart';
import '../../../helpers/fake_real_money_repository.dart';
import '../../../helpers/real_money_gate.dart';
import '../../../helpers/screen_harness.dart';

void main() {
  late FakeMarketRepository markets;
  late FakeRealMoneyRepository money;
  late FakeBiometricService biometrics;
  late FakeDialogService dialog;

  setUp(() {
    markets = FakeMarketRepository()
      ..onDetail = ((_) =>
          Ok<MarketDetail>(MarketDetail(market: sampleMarket())));
    money = FakeRealMoneyRepository();
    biometrics = FakeBiometricService();
    dialog = FakeDialogService();
  });

  tearDown(Get.reset);

  Future<void> open(
    WidgetTester tester, {
    String? ticker = 'SAMPLE-IDX-27JAN13',
    double textScale = 1,
  }) async {
    Get.put<RealMoneyOrderViewModel>(
      RealMoneyOrderViewModel(
        ticker: ticker,
        side: MarketSide.yes,
        markets: markets,
        money: money,
        gate: realMoneyGate(),
        biometrics: biometrics,
        dialog: dialog,
      ),
    );
    await pumpScreen(tester, const RealMoneyOrderView(), textScale: textScale);
    await tester.pump();
  }

  Finder button(String tooltip) => find.byTooltip(tooltip);

  bool enabled(WidgetTester tester, String tooltip) =>
      tester
          .widget<IconButton>(
            find.ancestor(
              of: button(tooltip),
              matching: find.byType(IconButton),
            ),
          )
          .onPressed !=
      null;

  testWidgets('the market, Yes or No, contracts and a summary whose price, '
      'fee and total are placeholders', (tester) async {
    await open(tester);
    await expectAccessibleScreen(tester);

    expect(find.text('Real-money order'), findsOneWidget);
    expect(find.text(sampleMarket().title), findsOneWidget);
    expect(find.text('Yes'), findsOneWidget);
    expect(find.text('No'), findsOneWidget);
    expect(find.text('Contracts'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(find.textContaining('[TODO: the price from Kalshi'), findsOneWidget);
    expect(find.textContaining("[TODO: Kalshi's fee"), findsOneWidget);
    expect(find.textContaining('[TODO: the total'), findsOneWidget);
    expect(find.text('Place order'), findsOneWidget);
    expect(find.text('This market is closed to new trades.'), findsNothing);

    final disclaimer = find.textContaining('[TODO: real-money disclosures');
    await tester.scrollUntilVisible(disclaimer, 200);
    await expectAccessibleScreen(tester);
    expect(disclaimer, findsOneWidget);
  });

  testWidgets('the stepper adds and removes contracts, never below one', (
    tester,
  ) async {
    await open(tester);

    expect(enabled(tester, 'Remove a contract'), isFalse);
    await tester.tap(button('Add a contract'));
    await tester.tap(button('Add a contract'));
    await tester.pump();

    expect(find.text('3'), findsOneWidget);
    expect(enabled(tester, 'Remove a contract'), isTrue);

    await tester.tap(button('Remove a contract'));
    await tester.pump();

    expect(find.text('2'), findsOneWidget);
  });

  testWidgets('Place order asks for the step-up and says real-money trading '
      "isn't available yet", (tester) async {
    await open(tester);

    await tester.tap(find.text('No'));
    await tester.tap(find.text('Place order'));
    await tester.pump();

    expect(biometrics.reasons, <BiometricReason>[
      BiometricReason.sensitiveAction,
    ]);
    expect(money.orders.single.order.side, MarketSide.no);
    expect(dialog.messages, <String>['real_money.not_available']);
  });

  testWidgets('a closed market says so and takes no order', (tester) async {
    markets.onDetail = (_) => Ok<MarketDetail>(
      MarketDetail(market: sampleMarket(status: MarketStatus.closed)),
    );
    await open(tester);

    await tester.tap(find.text('Place order'));
    await tester.pump();

    expect(find.text('This market is closed to new trades.'), findsOneWidget);
    expect(money.orders, isEmpty);
  });

  testWidgets('a ticker that failed the check is not found', (tester) async {
    await open(tester, ticker: null);

    expect(find.byType(EmptyView), findsOneWidget);
    expect(find.text('Place order'), findsNothing);
    expect(markets.detailCalls, isEmpty);
  });

  testWidgets('a failed load offers Try again, which loads again', (
    tester,
  ) async {
    markets.onDetail = (_) => const Err<MarketDetail>(NetworkFailure());
    await open(tester);

    expect(find.byType(ErrorView), findsOneWidget);

    markets.onDetail = (_) =>
        Ok<MarketDetail>(MarketDetail(market: sampleMarket()));
    await tester.tap(find.text('Try again'));
    await tester.pump();

    expect(find.text('Place order'), findsOneWidget);
    expect(markets.detailCalls, hasLength(2));
  });

  testWidgets('fits at 200% text', (tester) async {
    await open(tester, textScale: 2);
    await tester.scrollUntilVisible(find.text('Place order'), 200);
    await tester.pumpAndSettle();
    await expectAccessibleScreen(tester);

    expect(tester.takeException(), isNull);
  });
}

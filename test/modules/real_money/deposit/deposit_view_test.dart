import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/core/security/rasp_service.dart';
import 'package:foresight/domain/real_money_gate.dart';
import 'package:foresight/modules/real_money/deposit/deposit_view.dart';
import 'package:foresight/modules/real_money/deposit/deposit_view_model.dart';
import 'package:get/get.dart';

import '../../../helpers/fake_dialog_service.dart';
import '../../../helpers/fake_navigation_service.dart';
import '../../../helpers/fake_rasp_service.dart';
import '../../../helpers/fake_real_money_repository.dart';
import '../../../helpers/real_money_gate.dart';
import '../../../helpers/screen_harness.dart';

void main() {
  late FakeRealMoneyRepository money;
  late FakeDialogService dialog;
  late FakeNavigationService navigation;

  setUp(() {
    money = FakeRealMoneyRepository();
    dialog = FakeDialogService();
    navigation = FakeNavigationService();
  });

  tearDown(Get.reset);

  Future<void> open(
    WidgetTester tester, {
    RealMoneyGate? gate,
    double textScale = 1,
  }) async {
    Get.put<DepositViewModel>(
      DepositViewModel(
        money: money,
        navigation: navigation,
        gate: gate ?? realMoneyGate(),
        dialog: dialog,
      ),
    );
    await pumpScreen(tester, const DepositView(), textScale: textScale);
  }

  testWidgets('placeholders for what Kalshi needs and the disclaimer, and '
      'Continue', (tester) async {
    await open(tester);
    await expectAccessibleScreen(tester);

    expect(find.text('Add funds'), findsOneWidget);
    expect(find.textContaining('[TODO: how deposits work'), findsOneWidget);
    expect(
      find.textContaining('[TODO: real-money disclosures'),
      findsOneWidget,
    );
    expect(find.text('Continue'), findsOneWidget);
  });

  testWidgets('Continue goes to the stub, which says real-money trading '
      "isn't available yet", (tester) async {
    await open(tester);

    await tester.tap(find.text('Continue'));
    await tester.pump();

    expect(money.calls, <String>['startDeposit']);
    expect(dialog.messages, <String>['real_money.not_available']);
  });

  testWidgets('a compromised device sends nothing', (tester) async {
    await open(
      tester,
      gate: realMoneyGate(
        rasp: FakeRaspService(
          detected: <SecuritySignal>{SecuritySignal.debugger},
        ),
      ),
    );

    await tester.tap(find.text('Continue'));
    await tester.pump();

    expect(money.calls, isEmpty);
    expect(dialog.messages, <String>['real_money.blocked']);
  });

  testWidgets('links to the deposit limit in Limits', (tester) async {
    await open(tester);

    await tester.tap(find.text('Deposit limit'));

    expect(navigation.calls.single.route, Routes.limits);
  });

  testWidgets('fits at 200% text', (tester) async {
    await open(tester, textScale: 2);
    await tester.scrollUntilVisible(find.text('Continue'), 200);
    await tester.pumpAndSettle();
    await expectAccessibleScreen(tester);

    expect(tester.takeException(), isNull);
  });
}

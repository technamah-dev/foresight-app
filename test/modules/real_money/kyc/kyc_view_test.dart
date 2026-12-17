import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/security/rasp_service.dart';
import 'package:foresight/domain/real_money_gate.dart';
import 'package:foresight/modules/real_money/kyc/kyc_view.dart';
import 'package:foresight/modules/real_money/kyc/kyc_view_model.dart';
import 'package:get/get.dart';

import '../../../helpers/fake_dialog_service.dart';
import '../../../helpers/fake_rasp_service.dart';
import '../../../helpers/fake_real_money_repository.dart';
import '../../../helpers/real_money_gate.dart';
import '../../../helpers/screen_harness.dart';

void main() {
  late FakeRealMoneyRepository money;
  late FakeDialogService dialog;

  setUp(() {
    money = FakeRealMoneyRepository();
    dialog = FakeDialogService();
  });

  tearDown(Get.reset);

  Future<void> open(
    WidgetTester tester, {
    RealMoneyGate? gate,
    double textScale = 1,
  }) async {
    Get.put<KycViewModel>(
      KycViewModel(money: money, gate: gate ?? realMoneyGate(), dialog: dialog),
    );
    await pumpScreen(tester, const KycView(), textScale: textScale);
  }

  testWidgets('placeholders for what Kalshi needs and the disclaimer, and '
      'Start verification', (tester) async {
    await open(tester);
    await expectAccessibleScreen(tester);

    expect(find.text('Verify identity'), findsOneWidget);
    expect(find.textContaining('[TODO: what Kalshi needs'), findsOneWidget);
    expect(
      find.textContaining('[TODO: real-money disclosures'),
      findsOneWidget,
    );
    expect(find.text('Start verification'), findsOneWidget);
  });

  testWidgets(
    'Start verification goes to the stub, which says real-money trading '
    "isn't available yet",
    (tester) async {
      await open(tester);

      await tester.tap(find.text('Start verification'));
      await tester.pump();

      expect(money.calls, <String>['startVerification']);
      expect(dialog.messages, <String>['real_money.not_available']);
    },
  );

  testWidgets('a compromised device sends nothing', (tester) async {
    await open(
      tester,
      gate: realMoneyGate(
        rasp: FakeRaspService(
          detected: <SecuritySignal>{SecuritySignal.debugger},
        ),
      ),
    );

    await tester.tap(find.text('Start verification'));
    await tester.pump();

    expect(money.calls, isEmpty);
    expect(dialog.messages, <String>['real_money.blocked']);
  });

  testWidgets('fits at 200% text', (tester) async {
    await open(tester, textScale: 2);
    await tester.scrollUntilVisible(find.text('Start verification'), 200);
    await tester.pumpAndSettle();
    await expectAccessibleScreen(tester);

    expect(tester.takeException(), isNull);
  });
}

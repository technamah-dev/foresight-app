import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/security/rasp_service.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/domain/real_money_gate.dart';
import 'package:foresight/modules/real_money/deposit/deposit_view_model.dart';
import 'package:foresight/modules/real_money/kyc/kyc_view_model.dart';
import 'package:foresight/modules/real_money/withdraw/withdraw_view_model.dart';

import '../../helpers/fake_dialog_service.dart';
import '../../helpers/fake_navigation_service.dart';
import '../../helpers/fake_rasp_service.dart';
import '../../helpers/fake_real_money_repository.dart';
import '../../helpers/real_money_gate.dart';

void main() {
  late FakeRealMoneyRepository money;
  late FakeDialogService dialog;
  late FakeNavigationService navigation;

  setUp(() {
    money = FakeRealMoneyRepository();
    dialog = FakeDialogService();
    navigation = FakeNavigationService();
  });

  KycViewModel kyc([RealMoneyGate? gate]) =>
      KycViewModel(money: money, gate: gate ?? realMoneyGate(), dialog: dialog);

  DepositViewModel deposit() => DepositViewModel(
    money: money,
    navigation: navigation,
    gate: realMoneyGate(),
    dialog: dialog,
  );

  test('each step sends its own action to the Phase 2 repository', () async {
    await kyc().start();
    await deposit().start();
    await WithdrawViewModel(
      money: money,
      gate: realMoneyGate(),
      dialog: dialog,
    ).start();

    expect(money.calls, <String>[
      'startVerification',
      'startDeposit',
      'startWithdrawal',
    ]);
  });

  test("a failure shows the failure's message", () async {
    money.result = const Err<void>(NetworkFailure());
    final step = kyc();

    await step.start();

    expect(dialog.messages, <String>['failure.network']);
    expect(step.busy.value, isFalse);
  });

  test('a step Kalshi accepts shows nothing yet', () async {
    money.result = const Ok<void>(null);
    final step = kyc();

    await step.start();

    expect(dialog.messages, isEmpty);
    expect(step.busy.value, isFalse);
  });

  test('a compromised device sends nothing and says why', () async {
    final rasp = FakeRaspService(
      detected: <SecuritySignal>{SecuritySignal.appIntegrity},
    );

    await kyc(realMoneyGate(rasp: rasp)).start();

    expect(money.calls, isEmpty);
    expect(dialog.messages, <String>['real_money.blocked']);
  });

  test('with the flag off, it sends nothing', () async {
    await kyc(realMoneyGate(flag: false)).start();

    expect(money.calls, isEmpty);
    expect(dialog.messages, <String>['real_money.not_available']);
  });

  test(
    'for a user the server no longer finds eligible, it sends nothing',
    () async {
      await kyc(realMoneyGate(eligible: false)).start();

      expect(money.calls, isEmpty);
      expect(dialog.messages, <String>['real_money.not_available']);
    },
  );

  test('a second tap while it runs sends nothing more', () async {
    money.hold = Completer<void>();
    final step = kyc();

    final first = step.start();
    expect(step.busy.value, isTrue);
    await step.start();
    money.hold!.complete();
    await first;

    expect(money.calls, hasLength(1));
    expect(dialog.messages, hasLength(1));
  });

  test('closed while it runs, it shows nothing', () async {
    money.hold = Completer<void>();
    final step = kyc();

    final running = step.start();
    step.onClose();
    money.hold!.complete();
    await running;

    expect(dialog.messages, isEmpty);
  });

  test('Add funds links to the deposit limit', () {
    deposit().openLimits();

    expect(navigation.calls.single.route, Routes.limits);
  });
}

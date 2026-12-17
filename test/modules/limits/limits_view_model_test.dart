import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/limits.dart';
import 'package:foresight/domain/real_money_gate.dart';
import 'package:foresight/modules/limits/limits_view_model.dart';

import '../../helpers/fake_dialog_service.dart';
import '../../helpers/fake_engagement_repositories.dart';
import '../../helpers/fake_session_reminder_service.dart';
import '../../helpers/real_money_gate.dart';

/// Saves only when [answer] completes.
class _SlowSave extends FakeLimitsRepository {
  final Completer<Result<Limits>> answer = Completer<Result<Limits>>();

  @override
  Future<Result<Limits>> setReminder(int? minutes) => answer.future;
}

/// Reads only when [answer] completes.
class _SlowRead extends FakeLimitsRepository {
  final Completer<Result<Limits>> answer = Completer<Result<Limits>>();

  @override
  Future<Result<Limits>> limits() => answer.future;
}

void main() {
  late FakeLimitsRepository limits;
  late FakeSessionReminderService reminders;
  late FakeDialogService dialog;

  setUp(() {
    limits = FakeLimitsRepository();
    reminders = FakeSessionReminderService();
    dialog = FakeDialogService();
  });

  LimitsViewModel make({RealMoneyGate? gate}) => LimitsViewModel(
    limits: limits,
    reminders: reminders,
    dialog: dialog,
    gate: gate ?? realMoneyGate(flag: false),
  );

  test('the real-money limits show only while real money is open', () {
    expect(make().showsRealMoney, isFalse);
    expect(make(gate: realMoneyGate(eligible: false)).showsRealMoney, isFalse);
    expect(make(gate: realMoneyGate()).showsRealMoney, isTrue);
  });

  Future<LimitsViewModel> ready() async {
    final viewModel = make()..onReady();
    await pumpEventQueue();
    return viewModel;
  }

  Limits shown(LimitsViewModel viewModel) =>
      (viewModel.state.value as ViewData<Limits>).data;

  test('shows Off and the server options, and tells the reminder', () async {
    limits = FakeLimitsRepository(
      const Limits(sessionReminderMinutes: 30, reminderOptions: <int>[15, 30]),
    );
    final viewModel = await ready();

    expect(viewModel.options(shown(viewModel)), <int>[0, 15, 30]);
    expect(viewModel.selected(shown(viewModel)), 30);
    expect(reminders.told, <int?>[30]);
  });

  test('a failure can be retried', () async {
    limits.readFailure = const NetworkFailure();
    final viewModel = await ready();
    expect(viewModel.state.value, isA<ViewFailure<Limits>>());

    limits.readFailure = null;
    await viewModel.load();

    expect(viewModel.selected(shown(viewModel)), LimitsViewModel.off);
  });

  test('choosing saves it, tells the reminder and says so', () async {
    final viewModel = await ready();

    await viewModel.select(30);
    await viewModel.select(LimitsViewModel.off);

    expect(limits.saved, <int?>[30, null]);
    expect(reminders.told, <int?>[null, 30, null]);
    expect(viewModel.selected(shown(viewModel)), LimitsViewModel.off);
    expect(dialog.messages, <String>['limits.saved', 'limits.saved']);
    expect(viewModel.saving.value, isFalse);
  });

  test('the same choice, or none loaded, saves nothing', () async {
    final viewModel = make();
    await viewModel.select(30);

    viewModel.onReady();
    await pumpEventQueue();
    await viewModel.select(LimitsViewModel.off);

    expect(limits.saved, isEmpty);
  });

  test('a refused save shows why and keeps the old choice', () async {
    limits.saveFailure = const ServerFailure();
    final viewModel = await ready();

    await viewModel.select(15);

    expect(dialog.messages, <String>[const ServerFailure().messageKey]);
    expect(viewModel.selected(shown(viewModel)), LimitsViewModel.off);
    expect(reminders.told, <int?>[null]);
    expect(viewModel.saving.value, isFalse);
  });

  test('while saving, other choices wait; closed, nothing more', () async {
    final slow = _SlowSave();
    limits = slow;
    final viewModel = await ready();

    final saving = viewModel.select(15);
    expect(viewModel.saving.value, isTrue);
    await viewModel.select(30);
    viewModel.onClose();
    slow.answer.complete(
      const Ok<Limits>(
        Limits(sessionReminderMinutes: 15, reminderOptions: <int>[15]),
      ),
    );
    await saving;

    expect(dialog.messages, isEmpty);
    expect(reminders.told, <int?>[null]);
  });

  test('closed: no load, and a late answer is dropped', () async {
    make()
      ..onClose()
      ..onReady();
    await pumpEventQueue();
    expect(reminders.told, isEmpty);

    final slow = _SlowRead();
    limits = slow;
    final viewModel = make()
      ..onReady()
      ..onClose();
    slow.answer.complete(const Ok<Limits>(Limits(reminderOptions: <int>[15])));
    await pumpEventQueue();

    expect(viewModel.state.value, isA<ViewLoading<Limits>>());
    expect(reminders.told, isEmpty);
  });

  test('labels: Off, every minute, every n minutes', () {
    expect(LimitsViewModel.labelKey(0), 'limits.reminder_off');
    expect(LimitsViewModel.labelKey(1), 'limits.every_minute');
    expect(LimitsViewModel.labelKey(45), 'limits.every');
  });
}

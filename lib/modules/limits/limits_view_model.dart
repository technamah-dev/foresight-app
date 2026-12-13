import 'dart:async';

import 'package:foresight/app/startup/session_reminder_service.dart';
import 'package:foresight/core/services/dialog_service.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/limits.dart';
import 'package:foresight/data/repositories/limits_repository.dart';
import 'package:foresight/domain/real_money_gate.dart';
import 'package:get/get.dart';

/// Limits (Sprint 5 spec §4): session reminders, Off or one of the server's
/// options, saved with `PUT /limits`. The Phase 2 limits stay hidden.
class LimitsViewModel extends GetxController {
  LimitsViewModel({
    required this._limits,
    required this._reminders,
    required this._dialog,
    required this._gate,
  });

  /// The option that turns reminders off.
  static const int off = 0;

  final LimitsRepository _limits;
  final SessionReminderService _reminders;
  final DialogService _dialog;
  final RealMoneyGate _gate;

  final Rx<ViewState<Limits>> state = Rx<ViewState<Limits>>(
    const ViewLoading<Limits>(),
  );

  /// While a choice is saved, the others wait.
  final RxBool saving = false.obs;

  var _closed = false;
  var _generation = 0;

  /// Phase 2: the real-money limits show only while real money is open.
  bool get showsRealMoney => _gate.isOpen;

  /// The label key of an option; `@minutes` fills in the minutes.
  static String labelKey(int option) => switch (option) {
    off => 'limits.reminder_off',
    1 => 'limits.every_minute',
    _ => 'limits.every',
  };

  @override
  void onReady() {
    super.onReady();
    if (!_closed) unawaited(load());
  }

  @override
  void onClose() {
    _closed = true;
    super.onClose();
  }

  Future<void> load() async {
    final generation = ++_generation;
    state.value = const ViewLoading<Limits>();
    final result = await _limits.limits();
    if (_closed || generation != _generation) return;
    switch (result) {
      case Ok(:final value):
        // Another device may have changed it.
        _reminders.minutes = value.sessionReminderMinutes;
        state.value = ViewData<Limits>(value);
      case Err(:final failure):
        state.value = ViewFailure<Limits>(failure);
    }
  }

  /// [off] first, then the server's options.
  List<int> options(Limits limits) => <int>[off, ...limits.reminderOptions];

  int selected(Limits limits) => limits.sessionReminderMinutes ?? off;

  Future<void> select(int option) async {
    final limits = switch (state.value) {
      ViewData(:final data) => data,
      _ => null,
    };
    if (limits == null || saving.value || option == selected(limits)) return;
    saving.value = true;
    final result = await _limits.setReminder(option == off ? null : option);
    if (_closed) return;
    saving.value = false;
    switch (result) {
      case Ok(:final value):
        _generation++;
        _reminders.minutes = value.sessionReminderMinutes;
        state.value = ViewData<Limits>(value);
        _dialog.showMessage('limits.saved');
      case Err(:final failure):
        _dialog.showMessage(failure.messageKey);
    }
  }
}

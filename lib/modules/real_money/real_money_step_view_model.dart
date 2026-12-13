import 'package:flutter/foundation.dart';
import 'package:foresight/core/services/dialog_service.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/domain/real_money_gate.dart';
import 'package:get/get.dart';

/// One real-money step: verify identity, add funds or withdraw (Sprint 6
/// spec §4). A shell: its one action goes to the Phase 2 repository, whose
/// Kalshi TSV stub fails, so the screen says real-money trading isn't
/// available yet.
abstract class RealMoneyStepViewModel extends GetxController {
  RealMoneyStepViewModel({required this._gate, required this._dialog});

  final RealMoneyGate _gate;
  final DialogService _dialog;

  /// While the action runs; it does not start twice.
  final RxBool busy = false.obs;

  bool _closed = false;

  /// The step's action at Kalshi.
  @protected
  Future<Result<void>> run();

  @override
  void onClose() {
    _closed = true;
    super.onClose();
  }

  /// Asks the gate first: nothing is sent while real money is closed, or on
  /// a compromised device.
  Future<void> start() async {
    if (busy.value) return;
    if (!_gate.isOpen) {
      _dialog.showMessage('real_money.not_available');
      return;
    }
    if (!_gate.canAct) {
      _dialog.showMessage('real_money.blocked');
      return;
    }
    busy.value = true;
    final result = await run();
    if (_closed) return;
    busy.value = false;
    // TODO(owner): what follows a step Kalshi accepts (S6-1, S6-2).
    if (result case Err(:final failure)) {
      _dialog.showMessage(failure.messageKey);
    }
  }
}

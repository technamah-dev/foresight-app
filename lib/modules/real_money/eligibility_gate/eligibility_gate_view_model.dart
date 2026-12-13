import 'dart:async';

import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/repositories/eligibility_repository.dart';
import 'package:foresight/domain/real_money_gate.dart';
import 'package:get/get.dart';

/// What the real-money hub offers.
enum RealMoneyAccess {
  /// The steps.
  open,

  /// The steps, blocked: the device is compromised.
  blocked,

  /// The server's region check says no.
  notInRegion,

  /// The `realMoneyTrading` flag went off.
  off,
}

/// The real-money hub, Phase 2's eligibility gate (Sprint 6 spec §4). It
/// reads the server's region check again, then offers the steps. A shell: the
/// steps' screens hold `[TODO: ...]` until Kalshi's TSV details arrive.
class EligibilityGateViewModel extends GetxController {
  EligibilityGateViewModel({
    required this._eligibility,
    required this._session,
    required this._gate,
    required this._navigation,
  });

  final EligibilityRepository _eligibility;
  final SessionManager _session;
  final RealMoneyGate _gate;
  final NavigationService _navigation;

  final Rx<ViewState<RealMoneyAccess>> state = Rx<ViewState<RealMoneyAccess>>(
    const ViewLoading<RealMoneyAccess>(),
  );

  bool _closed = false;
  int _generation = 0;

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
    state.value = const ViewLoading<RealMoneyAccess>();
    final result = await _eligibility.check();
    if (_closed || generation != _generation) return;
    switch (result) {
      case Ok(:final value):
        // The guards read the session's copy of this answer.
        _session.applyServerState(isRealMoneyEligible: value.realMoneyAllowed);
        state.value = ViewData<RealMoneyAccess>(switch (value) {
          _ when !value.realMoneyAllowed => RealMoneyAccess.notInRegion,
          _ when !_gate.isOpen => RealMoneyAccess.off,
          _ when !_gate.canAct => RealMoneyAccess.blocked,
          _ => RealMoneyAccess.open,
        });
      case Err(:final failure):
        state.value = ViewFailure<RealMoneyAccess>(failure);
    }
  }

  void openVerify() => _openStep(Routes.realMoneyVerify);

  void openDeposit() => _openStep(Routes.realMoneyDeposit);

  void openWithdraw() => _openStep(Routes.realMoneyWithdraw);

  /// Limits protect the user, so they open on a blocked device too.
  void openLimits() => unawaited(_navigation.toNamed(Routes.limits));

  void _openStep(String route) {
    if (state.value case ViewData(data: RealMoneyAccess.open)) {
      unawaited(_navigation.toNamed(route));
    }
  }
}

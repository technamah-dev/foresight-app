import 'dart:async';

import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/security/biometric_service.dart';
import 'package:foresight/core/services/dialog_service.dart';
import 'package:foresight/core/utils/idempotency.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/real_money.dart';
import 'package:foresight/data/repositories/market_repository.dart';
import 'package:foresight/data/repositories/real_money_repository.dart';
import 'package:foresight/domain/real_money_gate.dart';
import 'package:get/get.dart';

/// A real-money order: a Phase 2 shell (Sprint 6 spec §4). The market's
/// title, Yes or No and a number of contracts; the price, fee and total are
/// placeholders until Kalshi's TSV details arrive. Place order asks the
/// gate, then biometrics or the device passcode, then sends the order to the
/// Kalshi TSV stub, which fails.
class RealMoneyOrderViewModel extends GetxController {
  RealMoneyOrderViewModel({
    required this._ticker,
    required MarketSide side,
    required this._markets,
    required this._money,
    required this._gate,
    required this._biometrics,
    required this._dialog,
    this._keys = const IdempotencyKeys(),
  }) : side = side.obs;

  /// Null when the route's ticker failed the allow-list check.
  final String? _ticker;
  final MarketRepository _markets;
  final RealMoneyRepository _money;
  final RealMoneyGate _gate;
  final BiometricService _biometrics;
  final DialogService _dialog;
  final IdempotencyKeys _keys;

  final Rx<ViewState<MarketDetail>> market = Rx<ViewState<MarketDetail>>(
    const ViewLoading<MarketDetail>(),
  );
  final Rx<MarketSide> side;
  final RxInt contracts = RealMoneyOrder.minContracts.obs;

  /// From Place order until the stub answers, the step-up included.
  final RxBool submitting = false.obs;

  /// One key per intent: sending the same order again reuses it.
  String? _intentKey;
  int _generation = 0;
  bool _closed = false;

  bool get _marketOpen => switch (market.value) {
    ViewData<MarketDetail>(:final data) => data.market.isOpen,
    _ => false,
  };

  /// The market loaded and takes no new orders.
  bool get marketClosed =>
      market.value is ViewData<MarketDetail> && !_marketOpen;

  bool get canRemove =>
      !submitting.value && contracts.value > RealMoneyOrder.minContracts;

  bool get canAdd =>
      !submitting.value && contracts.value < RealMoneyOrder.maxContracts;

  bool get canPlace => !submitting.value && _marketOpen;

  @override
  void onReady() {
    super.onReady();
    // GetX runs onReady after a frame; the screen may be gone by then.
    if (_closed) return;
    if (_ticker == null) {
      market.value = const ViewFailure<MarketDetail>(NotFoundFailure());
      return;
    }
    unawaited(load());
  }

  @override
  void onClose() {
    _closed = true;
    super.onClose();
  }

  Future<void> load() async {
    final ticker = _ticker;
    if (ticker == null) return;
    final generation = ++_generation;
    market.value = const ViewLoading<MarketDetail>();
    final result = await _markets.detail(ticker);
    if (_closed || generation != _generation) return;
    market.value = switch (result) {
      Ok(:final value) => ViewData<MarketDetail>(value),
      Err(:final failure) => ViewFailure<MarketDetail>(failure),
    };
  }

  void selectSide(MarketSide value) {
    if (submitting.value || value == side.value) return;
    side.value = value;
    _intentKey = null;
  }

  void addContract() {
    if (canAdd) _setContracts(contracts.value + 1);
  }

  void removeContract() {
    if (canRemove) _setContracts(contracts.value - 1);
  }

  void _setContracts(int value) {
    contracts.value = value;
    _intentKey = null;
  }

  Future<void> placeOrder() async {
    final ticker = _ticker;
    if (ticker == null || !canPlace) return;
    if (!_gate.isOpen) {
      _dialog.showMessage('real_money.not_available');
      return;
    }
    if (!_gate.canAct) {
      _dialog.showMessage('real_money.blocked');
      return;
    }
    submitting.value = true;
    final check = await _biometrics.authenticate(
      BiometricReason.sensitiveAction,
    );
    if (_closed) return;
    if (check != BiometricResult.success) {
      submitting.value = false;
      if (_stepUpMessage(check) case final message?) {
        _dialog.showMessage(message);
      }
      return;
    }
    // The device or session can change while the system prompt is open.
    if (!_gate.canAct) {
      submitting.value = false;
      _dialog.showMessage(
        _gate.isOpen ? 'real_money.blocked' : 'real_money.not_available',
      );
      return;
    }
    final order = RealMoneyOrder(
      ticker: ticker,
      side: side.value,
      contracts: contracts.value,
    );
    final key = _intentKey ??= _keys.next();
    final result = await _money.placeOrder(order, idempotencyKey: key);
    if (_closed) return;
    submitting.value = false;
    switch (result) {
      case Ok():
        // TODO(owner): what a placed real-money order shows (S6-2).
        _intentKey = null;
      case Err(:final failure):
        _dialog.showMessage(failure.messageKey);
    }
  }

  /// Build prompt §9: confirming a real-money trade needs biometrics or the
  /// device passcode, so a device with neither cannot place one. Nothing is
  /// said when the user dismissed the prompt.
  static String? _stepUpMessage(BiometricResult result) => switch (result) {
    BiometricResult.success || BiometricResult.cancelled => null,
    BiometricResult.unavailable => 'real_money.order.needs_lock',
    BiometricResult.lockedOut => 'app_lock.locked_out',
    BiometricResult.failed => 'app_lock.failed',
  };
}

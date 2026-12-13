import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/repositories/real_money_repository.dart';
import 'package:foresight/modules/real_money/real_money_step_view_model.dart';

/// Withdraw: a Phase 2 shell (Sprint 6 spec §4).
class WithdrawViewModel extends RealMoneyStepViewModel {
  WithdrawViewModel({
    required this._money,
    required super.gate,
    required super.dialog,
  });

  final RealMoneyRepository _money;

  @override
  Future<Result<void>> run() => _money.startWithdrawal();
}

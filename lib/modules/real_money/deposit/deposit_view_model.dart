import 'dart:async';

import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/repositories/real_money_repository.dart';
import 'package:foresight/modules/real_money/real_money_step_view_model.dart';

/// Add funds: a Phase 2 shell (Sprint 6 spec §4).
class DepositViewModel extends RealMoneyStepViewModel {
  DepositViewModel({
    required this._money,
    required this._navigation,
    required super.gate,
    required super.dialog,
  });

  final RealMoneyRepository _money;
  final NavigationService _navigation;

  @override
  Future<Result<void>> run() => _money.startDeposit();

  /// The deposit limit, in Limits.
  void openLimits() => unawaited(_navigation.toNamed(Routes.limits));
}

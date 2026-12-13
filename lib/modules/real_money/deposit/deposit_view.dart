import 'dart:async';

import 'package:flutter/material.dart';
import 'package:foresight/modules/real_money/deposit/deposit_view_model.dart';
import 'package:foresight/modules/real_money/real_money_step_body.dart';
import 'package:get/get.dart';

/// Add funds: a Phase 2 shell, screen protected by its route.
class DepositView extends GetView<DepositViewModel> {
  const DepositView({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('real_money.deposit.title'.tr)),
    body: RealMoneyStepBody(
      bodyKey: 'real_money.deposit.body',
      actionKey: 'common.continue',
      busy: controller.busy,
      onStart: () => unawaited(controller.start()),
      extra: TextButton(
        onPressed: controller.openLimits,
        child: Text('real_money.deposit.limit'.tr),
      ),
    ),
  );
}

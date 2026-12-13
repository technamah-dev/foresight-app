import 'dart:async';

import 'package:flutter/material.dart';
import 'package:foresight/modules/real_money/real_money_step_body.dart';
import 'package:foresight/modules/real_money/withdraw/withdraw_view_model.dart';
import 'package:get/get.dart';

/// Withdraw: a Phase 2 shell, screen protected by its route.
class WithdrawView extends GetView<WithdrawViewModel> {
  const WithdrawView({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('real_money.withdraw.title'.tr)),
    body: RealMoneyStepBody(
      bodyKey: 'real_money.withdraw.body',
      actionKey: 'common.continue',
      busy: controller.busy,
      onStart: () => unawaited(controller.start()),
    ),
  );
}

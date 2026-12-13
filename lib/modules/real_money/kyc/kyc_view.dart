import 'dart:async';

import 'package:flutter/material.dart';
import 'package:foresight/modules/real_money/kyc/kyc_view_model.dart';
import 'package:foresight/modules/real_money/real_money_step_body.dart';
import 'package:get/get.dart';

/// Verify identity: a Phase 2 shell, screen protected by its route.
class KycView extends GetView<KycViewModel> {
  const KycView({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('real_money.verify.title'.tr)),
    body: RealMoneyStepBody(
      bodyKey: 'real_money.verify.body',
      actionKey: 'real_money.verify.start',
      busy: controller.busy,
      onStart: () => unawaited(controller.start()),
    ),
  );
}

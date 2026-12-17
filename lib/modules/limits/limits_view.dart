import 'dart:async';

import 'package:flutter/material.dart';
import 'package:foresight/app/widgets/state_views.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/limits.dart';
import 'package:foresight/modules/limits/limits_view_model.dart';
import 'package:get/get.dart';

/// Limits: in Phase 1, session reminders only.
class LimitsView extends GetView<LimitsViewModel> {
  const LimitsView({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('limits.title'.tr)),
    body: SafeArea(
      child: Obx(
        () => switch (controller.state.value) {
          ViewData(data: final limits) => _Reminders(
            limits: limits,
            controller: controller,
          ),
          ViewFailure(:final failure) => ErrorView(
            failure: failure,
            onRetry: () => unawaited(controller.load()),
          ),
          _ => const LoadingView(),
        },
      ),
    ),
  );
}

class _Reminders extends StatelessWidget {
  const _Reminders({required this.limits, required this.controller});

  final Limits limits;
  final LimitsViewModel controller;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.symmetric(vertical: 8),
    children: <Widget>[
      ListTile(
        title: Text(
          'limits.reminders'.tr,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        subtitle: Text('limits.reminders_note'.tr),
      ),
      Obx(
        () => RadioGroup<int>(
          groupValue: controller.selected(limits),
          onChanged: (option) {
            if (option != null) unawaited(controller.select(option));
          },
          child: Column(
            children: <Widget>[
              for (final option in controller.options(limits))
                RadioListTile<int>(
                  value: option,
                  enabled: !controller.saving.value,
                  title: Text(
                    LimitsViewModel.labelKey(option)
                        .trParams(<String, String>{'minutes': '$option'}),
                  ),
                ),
            ],
          ),
        ),
      ),
    ],
  );
}

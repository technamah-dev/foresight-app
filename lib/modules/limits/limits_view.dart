import 'dart:async';

import 'package:flutter/material.dart';
import 'package:foresight/app/widgets/brand.dart';
import 'package:foresight/app/widgets/state_views.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/limits.dart';
import 'package:foresight/modules/limits/limits_view_model.dart';
import 'package:get/get.dart';

/// Limits: session reminders and, while real money is open (Phase 2), the
/// real-money limits as placeholders.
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
        leading: const IconTile(Icons.timer_outlined),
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
                  tileColor: Theme.of(context).colorScheme.surface,
                  activeColor: Theme.of(context).colorScheme.secondary,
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
      if (controller.showsRealMoney) const _RealMoneyLimits(),
    ],
  );
}

/// Phase 2: every limit waits on Kalshi and counsel (S6-3), and nothing can
/// be changed yet. Raising one will need the step-up (build prompt §9).
class _RealMoneyLimits extends StatelessWidget {
  const _RealMoneyLimits();

  static const List<(String, String)> _rows = <(String, String)>[
    ('real_money.limits.deposit', 'real_money.limits.deposit_todo'),
    ('real_money.limits.per_trade', 'real_money.limits.per_trade_todo'),
    ('real_money.limits.cool_off', 'real_money.limits.cool_off_todo'),
    (
      'real_money.limits.self_exclusion',
      'real_money.limits.self_exclusion_todo',
    ),
    ('real_money.support', 'real_money.support_note'),
  ];

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      const Divider(),
      ListTile(
        title: Text(
          'real_money.limits'.tr,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        subtitle: Text('real_money.limits.note'.tr),
      ),
      for (final (title, value) in _rows)
        ListTile(title: Text(title.tr), subtitle: Text(value.tr)),
    ],
  );
}

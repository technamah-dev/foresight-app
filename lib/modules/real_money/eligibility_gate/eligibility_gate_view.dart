import 'dart:async';

import 'package:flutter/material.dart';
import 'package:foresight/app/theme/app_spacing.dart';
import 'package:foresight/app/widgets/brand.dart';
import 'package:foresight/app/widgets/state_views.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/modules/real_money/eligibility_gate/eligibility_gate_view_model.dart';
import 'package:get/get.dart';

/// Real money: the Phase 2 hub. Hidden: its route needs the flag and the
/// server's eligibility.
class EligibilityGateView extends GetView<EligibilityGateViewModel> {
  const EligibilityGateView({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('real_money.title'.tr)),
    body: SafeArea(
      child: Obx(
        () => switch (controller.state.value) {
          ViewData(data: final access) => switch (access) {
            RealMoneyAccess.open || RealMoneyAccess.blocked => _Steps(
              open: access == RealMoneyAccess.open,
              controller: controller,
            ),
            RealMoneyAccess.notInRegion => const EmptyView(
              titleKey: 'real_money.not_in_region_title',
              messageKey: 'real_money.practice_body',
              icon: Icons.public_off_outlined,
            ),
            RealMoneyAccess.off => const EmptyView(
              titleKey: 'real_money.off_title',
              messageKey: 'real_money.practice_body',
              icon: Icons.pause_circle_outline,
            ),
          },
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

class _Steps extends StatelessWidget {
  const _Steps({required this.open, required this.controller});

  final bool open;
  final EligibilityGateViewModel controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.s8),
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.s16,
            vertical: AppSpacing.s8,
          ),
          child: Text('real_money.intro'.tr, style: theme.textTheme.bodyLarge),
        ),
        if (!open)
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.s16,
              vertical: AppSpacing.s8,
            ),
            child: Text(
              'real_money.blocked'.tr,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ),
        _Step(
          icon: Icons.badge_outlined,
          titleKey: 'real_money.verify.title',
          onTap: open ? controller.openVerify : null,
        ),
        _Step(
          icon: Icons.account_balance_wallet_outlined,
          titleKey: 'real_money.deposit.title',
          onTap: open ? controller.openDeposit : null,
        ),
        _Step(
          icon: Icons.payments_outlined,
          titleKey: 'real_money.withdraw.title',
          onTap: open ? controller.openWithdraw : null,
        ),
        _Step(
          icon: Icons.shield_outlined,
          titleKey: 'real_money.limits',
          onTap: controller.openLimits,
        ),
        ListTile(
          leading: const IconTile(Icons.support_agent_outlined),
          title: Text('real_money.support'.tr),
          subtitle: Text('real_money.support_note'.tr),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.s16,
            AppSpacing.s16,
            AppSpacing.s16,
            AppSpacing.s8,
          ),
          child: Text(
            'real_money.disclaimer'.tr,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.icon, required this.titleKey, this.onTap});

  final IconData icon;
  final String titleKey;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: IconTile(icon),
    title: Text(titleKey.tr),
    trailing: const Icon(Icons.chevron_right),
    enabled: onTap != null,
    onTap: onTap,
  );
}

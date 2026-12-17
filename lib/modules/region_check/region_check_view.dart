import 'dart:async';

import 'package:flutter/material.dart';
import 'package:foresight/app/theme/app_spacing.dart';
import 'package:foresight/app/widgets/brand.dart';
import 'package:foresight/app/widgets/practice_disclaimer.dart';
import 'package:foresight/app/widgets/primary_button.dart';
import 'package:foresight/app/widgets/state_views.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/modules/region_check/region_check_view_model.dart';
import 'package:get/get.dart';

class RegionCheckView extends GetView<RegionCheckViewModel> {
  const RegionCheckView({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('region_check.title'.tr)),
    body: SafeArea(
      child: Obx(
        () => switch (controller.state.value) {
          ViewData(data: final status) => _Status(
            status: status,
            controller: controller,
          ),
          ViewFailure(:final failure) => ErrorView(
            failure: failure,
            onRetry: () => unawaited(controller.load()),
          ),
          _ => const LoadingView(labelKey: 'region_check.checking'),
        },
      ),
    ),
  );
}

class _Status extends StatelessWidget {
  const _Status({required this.status, required this.controller});

  final RegionStatus status;
  final RegionCheckViewModel controller;

  static const double _iconSize = 48;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final (icon, title, body) = switch (status) {
      RegionStatus.blocked => (
        Icons.public_off,
        'region_check.blocked_title',
        'region_check.blocked_body',
      ),
      RegionStatus.practiceOnly => (
        Icons.school_outlined,
        'region_check.practice_title',
        'region_check.practice_body',
      ),
      RegionStatus.realMoney => (
        Icons.check_circle_outline,
        'region_check.real_money_title',
        'region_check.real_money_body',
      ),
    };
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.screenHorizontal,
        vertical: AppSpacing.screenVertical,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          ExcludeSemantics(
            child: Center(
              child: IconTile(
                icon,
                size: _iconSize * 1.5,
                color: status == RegionStatus.blocked
                    ? colors.error
                    : colors.secondary,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.s16),
          Semantics(
            header: true,
            child: Text(
              title.tr,
              style: theme.textTheme.headlineSmall,
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: AppSpacing.s8),
          Text(
            body.tr,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: colors.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.s24),
          ...switch (status) {
            RegionStatus.blocked => <Widget>[
              PrimaryButton(
                label: 'common.sign_out'.tr,
                onPressed: () => unawaited(controller.signOut()),
              ),
              const SizedBox(height: AppSpacing.s8),
              TextButton(
                onPressed: controller.deleteAccount,
                child: Text('common.delete_account'.tr),
              ),
            ],
            RegionStatus.practiceOnly => <Widget>[
              const PracticeDisclaimer(),
              const SizedBox(height: AppSpacing.s16),
              PrimaryButton(
                label: 'common.continue'.tr,
                onPressed: controller.continueToAgeRisk,
              ),
              const SizedBox(height: AppSpacing.s8),
              Obx(() {
                final requested = controller.notifyRequested.value;
                return OutlinedButton(
                  onPressed: requested || controller.notifying.value
                      ? null
                      : () => unawaited(controller.notifyMe()),
                  child: Text(
                    requested
                        ? 'region_check.notify_requested'.tr
                        : 'region_check.notify'.tr,
                    textAlign: TextAlign.center,
                  ),
                );
              }),
            ],
            RegionStatus.realMoney => <Widget>[
              const PracticeDisclaimer(),
              const SizedBox(height: AppSpacing.s16),
              PrimaryButton(
                label: 'common.continue'.tr,
                onPressed: controller.continueToAgeRisk,
              ),
            ],
          },
        ],
      ),
    );
  }
}

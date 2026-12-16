import 'dart:async';

import 'package:flutter/material.dart';
import 'package:foresight/app/theme/app_spacing.dart';
import 'package:foresight/app/theme/semantic_colors.dart';
import 'package:foresight/app/widgets/brand.dart';
import 'package:foresight/app/widgets/primary_button.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/modules/account_deletion/account_deletion_view_model.dart';
import 'package:get/get.dart';

/// Screenshots are blocked here (ScreenProtectionMiddleware on the route).
class AccountDeletionView extends GetView<AccountDeletionViewModel> {
  const AccountDeletionView({super.key});

  static const double _iconSize = 48;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text('account_deletion.title'.tr)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.screenHorizontal,
            vertical: AppSpacing.screenVertical,
          ),
          child: Obx(() {
            final state = controller.state.value;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                ExcludeSemantics(
                  child: Center(
                    child: IconTile(
                      Icons.delete_forever_outlined,
                      size: _iconSize,
                      color: SemanticColors.of(context).warning,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.s16),
                Semantics(
                  header: true,
                  child: Text(
                    'account_deletion.heading'.tr,
                    style: theme.textTheme.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: AppSpacing.s8),
                Text(
                  'account_deletion.body'.tr,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.s16),
                CheckboxListTile(
                  value: controller.understood.value,
                  onChanged: controller.deleting
                      ? null
                      : (value) => controller.understood.value = value ?? false,
                  title: Text('account_deletion.understand'.tr),
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: EdgeInsets.zero,
                ),
                if (state case ViewFailure(:final failure)) ...<Widget>[
                  const SizedBox(height: AppSpacing.s8),
                  Text(
                    failure.messageKey.tr,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.error,
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.s16),
                if (controller.codeSent.value) ...[
                  TextField(
                    key: ValueKey(controller.delivery),
                    enabled: !controller.deleting,
                    onChanged: (value) => controller.code.value = value,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    obscureText: true,
                    enableSuggestions: false,
                    autocorrect: false,
                    decoration: InputDecoration(
                      labelText: 'account_deletion.code'.tr,
                    ),
                  ),
                  TextButton(
                    onPressed: controller.deleting
                        ? null
                        : () => unawaited(controller.sendCode()),
                    child: Text('account_deletion.resend'.tr),
                  ),
                ],
                if (!controller.codeSent.value)
                  PrimaryButton(
                    label: 'account_deletion.send'.tr,
                    loading: controller.deleting,
                    onPressed:
                        controller.understood.value && !controller.deleting
                        ? () => unawaited(controller.sendCode())
                        : null,
                  )
                else
                  PrimaryButton(
                    label: 'account_deletion.delete'.tr,
                    destructive: true,
                    loading: controller.deleting,
                    onPressed: controller.canDelete
                        ? () => unawaited(controller.delete())
                        : null,
                  ),
              ],
            );
          }),
        ),
      ),
    );
  }
}

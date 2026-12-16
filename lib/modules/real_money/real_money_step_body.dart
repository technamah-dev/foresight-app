import 'package:flutter/material.dart';
import 'package:foresight/app/theme/app_spacing.dart';
import 'package:foresight/app/widgets/brand.dart';
import 'package:foresight/app/widgets/primary_button.dart';
import 'package:get/get.dart';

/// What every real-money step shows: what the step is (`[TODO: ...]` until
/// Kalshi's TSV details arrive), the disclaimer and its one action.
class RealMoneyStepBody extends StatelessWidget {
  const RealMoneyStepBody({
    required this.bodyKey,
    required this.actionKey,
    required this.busy,
    required this.onStart,
    this.extra,
    super.key,
  });

  final String bodyKey;
  final String actionKey;
  final RxBool busy;
  final VoidCallback onStart;

  /// Shown under the disclaimer, such as a link to a limit.
  final Widget? extra;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.screenHorizontal,
          vertical: AppSpacing.screenVertical,
        ),
        children: <Widget>[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.s16),
              child: Column(
                children: [
                  const IconTile(Icons.shield_outlined, size: 56),
                  const SizedBox(height: AppSpacing.s12),
                  Text(bodyKey.tr, style: theme.textTheme.bodyLarge),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sectionGap),
          Text(
            'real_money.disclaimer'.tr,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          if (extra case final extra?) ...<Widget>[
            const SizedBox(height: AppSpacing.s8),
            extra,
          ],
          const SizedBox(height: AppSpacing.s24),
          Obx(
            () => PrimaryButton(
              label: actionKey.tr,
              loading: busy.value,
              onPressed: onStart,
            ),
          ),
        ],
      ),
    );
  }
}

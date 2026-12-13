import 'package:flutter/material.dart';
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
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          Text(bodyKey.tr, style: theme.textTheme.bodyLarge),
          const SizedBox(height: 16),
          Text(
            'real_money.disclaimer'.tr,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          if (extra case final extra?) ...<Widget>[
            const SizedBox(height: 8),
            extra,
          ],
          const SizedBox(height: 24),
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

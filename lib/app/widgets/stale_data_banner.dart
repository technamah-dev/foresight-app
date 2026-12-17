import 'package:flutter/material.dart';
import 'package:foresight/app/theme/app_spacing.dart';
import 'package:foresight/app/theme/semantic_colors.dart';
import 'package:get/get.dart';

/// Shown above data that a refresh could not update: the data stays, and
/// this says it may be out of date. Announced when it appears. Market
/// screens say prices; other screens pass `common.stale`.
class StaleDataBanner extends StatelessWidget {
  const StaleDataBanner({
    this.onRetry,
    this.messageKey = 'market.stale',
    super.key,
  });

  final VoidCallback? onRetry;
  final String messageKey;

  @override
  Widget build(BuildContext context) {
    final colors = SemanticColors.of(context);
    final theme = Theme.of(context);
    final onRetry = this.onRetry;
    return Semantics(
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.warningContainer,
          borderRadius: BorderRadius.circular(AppRadius.button),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.s12,
            vertical: AppSpacing.s4,
          ),
          child: Row(
            children: <Widget>[
              ExcludeSemantics(
                child: Icon(Icons.cloud_off_outlined, color: colors.warning),
              ),
              const SizedBox(width: AppSpacing.s8),
              // Retry sits beside the message while both fit, and moves
              // under it at large text sizes.
              Expanded(
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.s8,
                      ),
                      child: Text(
                        messageKey.tr,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.warning,
                        ),
                      ),
                    ),
                    if (onRetry != null)
                      TextButton(
                        onPressed: onRetry,
                        style: TextButton.styleFrom(
                          foregroundColor: colors.warning,
                        ),
                        child: Text('common.retry'.tr),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

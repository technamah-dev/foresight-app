import 'package:flutter/material.dart';
import 'package:foresight/app/theme/app_spacing.dart';
import 'package:foresight/app/theme/semantic_colors.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:get/get.dart';

/// Why an action failed, on the warning colours, announced when it appears:
/// the trade sheet's order, the position's sale.
class FailureNote extends StatelessWidget {
  const FailureNote({required this.failure, super.key});

  final AppFailure failure;

  @override
  Widget build(BuildContext context) {
    final colors = SemanticColors.of(context);
    return Semantics(
      liveRegion: true,
      container: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.warningContainer,
          borderRadius: const BorderRadius.all(Radius.circular(AppRadius.card)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.s12),
          child: Text(
            failure.messageKey.tr,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: colors.warning),
          ),
        ),
      ),
    );
  }
}

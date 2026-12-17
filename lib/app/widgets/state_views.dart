import 'package:flutter/material.dart';
import 'package:foresight/app/theme/app_spacing.dart';
import 'package:foresight/app/widgets/brand.dart';
import 'package:foresight/app/widgets/primary_button.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:get/get.dart';

/// A centred progress indicator, announced as [labelKey].
class LoadingView extends StatelessWidget {
  const LoadingView({this.labelKey = 'common.loading', super.key});

  final String labelKey;

  @override
  Widget build(BuildContext context) =>
      Center(child: CircularProgressIndicator(semanticsLabel: labelKey.tr));
}

/// A failure's message with Retry, and an optional second action. Scrolls
/// instead of overflowing at large text sizes.
class ErrorView extends StatelessWidget {
  const ErrorView({
    required this.failure,
    required this.onRetry,
    this.titleKey,
    this.secondaryLabelKey,
    this.onSecondary,
    super.key,
  });

  final AppFailure failure;
  final VoidCallback onRetry;
  final String? titleKey;
  final String? secondaryLabelKey;
  final VoidCallback? onSecondary;

  static const double _iconSize = 48;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final title = titleKey;
    final secondary = secondaryLabelKey;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.screenHorizontal,
          vertical: AppSpacing.screenVertical,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ExcludeSemantics(
              child: IconTile(
                Icons.error_outline_rounded,
                size: _iconSize * 1.45,
                color: colors.error,
              ),
            ),
            const SizedBox(height: AppSpacing.s16),
            if (title != null) ...<Widget>[
              Semantics(
                header: true,
                child: Text(
                  title.tr,
                  style: theme.textTheme.titleLarge,
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: AppSpacing.s8),
            ],
            Text(
              failure.messageKey.tr,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: colors.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.s24),
            PrimaryButton(label: 'common.retry'.tr, onPressed: onRetry),
            if (secondary != null && onSecondary != null) ...<Widget>[
              const SizedBox(height: AppSpacing.s8),
              TextButton(onPressed: onSecondary, child: Text(secondary.tr)),
            ],
          ],
        ),
      ),
    );
  }
}

/// Nothing to show: an icon, a message, and an optional action such as
/// clearing a search. Scrolls instead of overflowing at large text sizes.
class EmptyView extends StatelessWidget {
  const EmptyView({
    required this.messageKey,
    this.titleKey,
    this.icon = Icons.inbox_outlined,
    this.actionLabelKey,
    this.onAction,
    super.key,
  });

  final String messageKey;
  final String? titleKey;
  final IconData icon;
  final String? actionLabelKey;
  final VoidCallback? onAction;

  static const double _iconSize = 48;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final title = titleKey;
    final action = actionLabelKey;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.screenHorizontal,
          vertical: AppSpacing.screenVertical,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ExcludeSemantics(child: IconTile(icon, size: _iconSize * 1.45)),
            const SizedBox(height: AppSpacing.s16),
            if (title != null) ...<Widget>[
              Semantics(
                header: true,
                child: Text(
                  title.tr,
                  style: theme.textTheme.titleMedium,
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: AppSpacing.s8),
            ],
            Text(
              messageKey.tr,
              style: theme.textTheme.bodyMedium?.copyWith(color: muted),
              textAlign: TextAlign.center,
            ),
            if (action != null && onAction != null) ...<Widget>[
              const SizedBox(height: AppSpacing.s16),
              OutlinedButton(onPressed: onAction, child: Text(action.tr)),
            ],
          ],
        ),
      ),
    );
  }
}

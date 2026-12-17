import 'package:flutter/material.dart';
import 'package:foresight/app/theme/app_spacing.dart';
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
              child: Icon(
                Icons.error_outline,
                size: _iconSize,
                color: colors.onSurfaceVariant,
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

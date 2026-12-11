import 'package:flutter/material.dart';
import 'package:foresight/app/theme/semantic_colors.dart';

/// The full-width main action of a screen. [label] is already translated.
/// While [loading], it shows a progress indicator, keeps its label for screen
/// readers and ignores taps. A null [onPressed] disables it.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    required this.label,
    required this.onPressed,
    this.loading = false,
    this.destructive = false,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool loading;

  /// For actions that cannot be undone, such as deleting the account.
  final bool destructive;

  static const double _indicatorSize = 20;
  static const double _indicatorStroke = 2;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        onPressed: loading ? null : onPressed,
        style: destructive
            ? FilledButton.styleFrom(
                backgroundColor: SemanticColors.of(context).warning,
                foregroundColor: colors.onPrimary,
              )
            : null,
        child: loading
            ? Semantics(
                label: label,
                child: SizedBox.square(
                  dimension: _indicatorSize,
                  child: CircularProgressIndicator(
                    strokeWidth: _indicatorStroke,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              )
            : Text(label, textAlign: TextAlign.center),
      ),
    );
  }
}

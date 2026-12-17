import 'package:flutter/material.dart';
import 'package:foresight/app/theme/app_spacing.dart';
import 'package:foresight/app/theme/app_typography.dart';

/// One line of a [DetailCard]: a label and its value, both already
/// translated.
final class DetailRow {
  const DetailRow(this.label, this.value, {this.valueLabel});

  final String label;
  final String value;

  /// What a screen reader says for the value when the text alone would not
  /// do: "Up 2 points" for "▲ 2 points".
  final String? valueLabel;
}

/// Label and value rows on a tinted card, with an optional note under them:
/// the trade summary, the order result, a position. Every row reads out as
/// one "label, value" pair. Long values wrap at the end of their row.
class DetailCard extends StatelessWidget {
  const DetailCard({required this.rows, this.note, super.key});

  final List<DetailRow> rows;

  /// Already translated.
  final String? note;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final labelStyle = theme.textTheme.bodyMedium?.copyWith(
      color: colors.onSurfaceVariant,
    );
    final valueStyle = theme.textTheme.bodyMedium?.copyWith(
      color: colors.onSurface,
      fontWeight: AppTypography.bold,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final note = this.note;

    Widget row(DetailRow row) {
      final valueLabel = row.valueLabel;
      final value = Text(
        row.value,
        style: valueStyle,
        textAlign: TextAlign.end,
      );
      return MergeSemantics(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.s4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(child: Text(row.label, style: labelStyle)),
              const SizedBox(width: AppSpacing.s12),
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.topEnd,
                  child: valueLabel == null
                      ? value
                      : Semantics(
                          label: valueLabel,
                          excludeSemantics: true,
                          child: value,
                        ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.outlineVariant),
        borderRadius: const BorderRadius.all(Radius.circular(AppRadius.card)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.cardPaddingDense,
          vertical: AppSpacing.s8,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            for (final (index, line) in rows.indexed) ...[
              if (index > 0) const Divider(),
              row(line),
            ],
            if (note != null)
              Padding(
                padding: const EdgeInsets.only(
                  top: AppSpacing.s6,
                  bottom: AppSpacing.s4,
                ),
                child: Text(
                  note,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

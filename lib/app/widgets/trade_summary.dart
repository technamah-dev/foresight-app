import 'package:flutter/material.dart';
import 'package:foresight/app/formatters.dart';
import 'package:foresight/app/theme/app_spacing.dart';
import 'package:foresight/app/theme/app_typography.dart';
import 'package:foresight/app/widgets/points_text.dart';
import 'package:foresight/data/models/points.dart';
import 'package:foresight/data/models/practice.dart';
import 'package:get/get.dart';

/// Shares, max payout, max loss and fee of a trade. The trade sheet shows an
/// estimate, the order result the fill; Phase 2 will reuse it for real
/// trades. Every row reads out as one "label, value" pair.
class TradeSummary extends StatelessWidget {
  const TradeSummary({
    required this.contracts,
    required this.maxPayout,
    required this.maxLoss,
    required this.fee,
    this.isEstimate = false,
    super.key,
  });

  /// Before the order: says the numbers are estimates.
  TradeSummary.estimate(OrderEstimate estimate, {Key? key})
    : this(
        contracts: estimate.contracts,
        maxPayout: estimate.maxPayout,
        maxLoss: estimate.maxLoss,
        fee: estimate.fee,
        isEstimate: true,
        key: key,
      );

  /// After the order: what the server filled.
  TradeSummary.fill(OrderFill fill, {Key? key})
    : this(
        contracts: fill.contracts,
        maxPayout: fill.maxPayout,
        maxLoss: fill.maxLoss,
        fee: fill.fee,
        key: key,
      );

  final int contracts;
  final Points maxPayout;
  final Points maxLoss;
  final Points fee;
  final bool isEstimate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final labelStyle = theme.textTheme.bodyMedium?.copyWith(
      color: colors.onSurfaceVariant,
    );
    final valueStyle = theme.textTheme.bodyMedium?.copyWith(
      color: colors.onSurface,
      fontWeight: AppTypography.semiBold,
    );
    Widget row(String labelKey, String value) => MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.s6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(child: Text(labelKey.tr, style: labelStyle)),
            const SizedBox(width: AppSpacing.s12),
            Expanded(
              child: Align(
                alignment: AlignmentDirectional.topEnd,
                child: Text(value, style: valueStyle, textAlign: TextAlign.end),
              ),
            ),
          ],
        ),
      ),
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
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
            row('trade_summary.shares', Formatters.count(contracts)),
            row('trade_summary.max_payout', PointsText.amount(maxPayout)),
            row('trade_summary.max_loss', PointsText.amount(maxLoss)),
            row('trade_summary.fee', PointsText.amount(fee)),
            if (isEstimate)
              Padding(
                padding: const EdgeInsets.only(
                  top: AppSpacing.s6,
                  bottom: AppSpacing.s4,
                ),
                child: Text(
                  'trade_summary.estimate_note'.tr,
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

import 'package:flutter/material.dart';
import 'package:foresight/app/formatters.dart';
import 'package:foresight/app/widgets/detail_card.dart';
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
  Widget build(BuildContext context) => DetailCard(
    rows: <DetailRow>[
      DetailRow('trade_summary.shares'.tr, Formatters.count(contracts)),
      DetailRow('trade_summary.max_payout'.tr, PointsText.amount(maxPayout)),
      DetailRow('trade_summary.max_loss'.tr, PointsText.amount(maxLoss)),
      DetailRow('trade_summary.fee'.tr, PointsText.amount(fee)),
    ],
    note: isEstimate ? 'trade_summary.estimate_note'.tr : null,
  );
}

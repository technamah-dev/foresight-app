import 'package:flutter/material.dart';
import 'package:foresight/app/formatters.dart';
import 'package:foresight/app/theme/app_spacing.dart';
import 'package:foresight/app/theme/app_typography.dart';
import 'package:foresight/app/theme/semantic_colors.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/price.dart';
import 'package:get/get.dart';

/// A side's price, "Yes 41", on the side's colours. The label is always
/// there, so Yes and No are never told apart by colour alone.
class PricePill extends StatelessWidget {
  const PricePill({required this.side, required this.price, super.key});

  final MarketSide side;

  /// Null while nobody offers this side.
  final Price? price;

  @override
  Widget build(BuildContext context) {
    final colors = SemanticColors.of(context);
    final (foreground, background, label) = switch (side) {
      MarketSide.yes => (colors.yes, colors.yesContainer, 'market.yes'.tr),
      MarketSide.no => (colors.no, colors.noContainer, 'market.no'.tr),
    };
    final price = this.price;
    final value = price == null
        ? 'market.no_price'.tr
        : Formatters.price(price);
    final text = '$label $value';
    return Semantics(
      label: price == null
          ? 'market.side_no_price'.trParams(<String, String>{'side': label})
          : text,
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(AppRadius.pill),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.s12,
            vertical: AppSpacing.s8,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                side == MarketSide.yes
                    ? Icons.check_rounded
                    : Icons.close_rounded,
                size: 14,
                color: foreground,
              ),
              const SizedBox(width: AppSpacing.s4),
              Flexible(
                child: Text(
                  text,
                  style: AppTypography.badge.copyWith(color: foreground),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

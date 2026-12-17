import 'package:flutter/material.dart';
import 'package:foresight/app/formatters.dart';
import 'package:foresight/app/theme/app_spacing.dart';
import 'package:foresight/app/theme/app_typography.dart';
import 'package:foresight/app/widgets/brand.dart';
import 'package:foresight/app/widgets/category_chips.dart';
import 'package:foresight/app/widgets/price_pill.dart';
import 'package:foresight/data/models/market.dart';
import 'package:get/get.dart';

/// One market in a list: its category, question, chance and the change since
/// the previous day, both prices, volume and close date. [featured] is the
/// larger card at the top of Home.
class MarketCard extends StatelessWidget {
  const MarketCard({
    required this.market,
    required this.onTap,
    this.featured = false,
    super.key,
  });

  final MarketSummary market;
  final VoidCallback onTap;
  final bool featured;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = featured ? Spotlight.colors : theme.colorScheme;
    final ink = featured ? colors.onPrimary : colors.onSurface;
    final muted = featured
        ? colors.secondaryContainer
        : colors.onSurfaceVariant;
    final chance = market.chance;
    final change = market.chanceChange;
    final close = market.closeTime;
    final volume = market.volume24h ?? market.volume;
    final status = statusKey(market.status);
    final details = <String>[
      if (volume != null)
        'market.traded'.trParams(<String, String>{
          'volume': Formatters.quantity(volume),
        }),
      if (close != null)
        'market.closes'.trParams(<String, String>{
          'date': Formatters.date(close),
        }),
    ];
    final titleStyle = featured
        ? theme.textTheme.titleLarge
        : theme.textTheme.titleSmall;
    final chanceStyle = featured
        ? theme.textTheme.headlineSmall
        : theme.textTheme.titleMedium;
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Wrap(
                spacing: AppSpacing.s8,
                runSpacing: AppSpacing.s4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  MarketCategoryLabel(market, inverse: featured),
                  if (status != null)
                    Text(
                      status.tr,
                      style: AppTypography.badge.copyWith(color: ink),
                    ),
                ],
              ),
            ),
            Icon(Icons.north_east_rounded, size: 18, color: muted),
          ],
        ),
        const SizedBox(height: AppSpacing.s8),
        Text(
          market.title,
          style: titleStyle?.copyWith(
            color: ink,
            letterSpacing: featured ? -.45 : -.16,
          ),
        ),
        const SizedBox(height: AppSpacing.s10),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpacing.s8,
          runSpacing: AppSpacing.s8,
          children: [
            if (chance != null)
              Wrap(
                spacing: AppSpacing.s8,
                runSpacing: AppSpacing.s4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'market.chance'.trParams(<String, String>{
                      'percent': Formatters.chance(chance),
                    }),
                    style: chanceStyle?.copyWith(
                      color: featured ? ink : colors.secondary,
                      fontWeight: AppTypography.extraBold,
                      letterSpacing: -.5,
                    ),
                  ),
                  if (change != null) ChangeLabel(change: change, color: muted),
                ],
              ),
            Wrap(
              spacing: AppSpacing.s8,
              runSpacing: AppSpacing.s6,
              children: [
                PricePill(side: MarketSide.yes, price: market.yesAsk),
                PricePill(side: MarketSide.no, price: market.noAsk),
              ],
            ),
          ],
        ),
        if (chance != null) ...[
          const SizedBox(height: AppSpacing.s8),
          ExcludeSemantics(
            child: LinearProgressIndicator(
              value: chance.tenThousandths / 10000,
              color: featured ? colors.onPrimary : colors.secondary,
              backgroundColor: featured
                  ? colors.onPrimary.withValues(alpha: .22)
                  : colors.surfaceContainerHighest,
              minHeight: 5,
              borderRadius: BorderRadius.circular(4),
              stopIndicatorRadius: 0,
            ),
          ),
        ],
        if (details.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.s8),
          Text(
            details.join(' · '),
            style: AppTypography.caption.copyWith(color: muted),
          ),
        ],
      ],
    );
    if (featured) return Spotlight(onTap: onTap, child: body);
    return Card(
      child: Semantics(
        button: true,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.cardPaddingDense),
            child: body,
          ),
        ),
      ),
    );
  }

  /// The translation key of a status worth a label: anything but open.
  static String? statusKey(MarketStatus status) => switch (status) {
    MarketStatus.open => null,
    MarketStatus.upcoming => 'market.status.upcoming',
    MarketStatus.closed => 'market.status.closed',
    MarketStatus.settled => 'market.status.settled',
    MarketStatus.unknown => 'market.status.unknown',
  };

  /// A Phase 1 category's name; any other category as the server sends it.
  static String categoryLabel(MarketSummary market) =>
      switch (market.knownCategory) {
        MarketCategory.economy => 'category.economy'.tr,
        MarketCategory.crypto => 'category.crypto'.tr,
        MarketCategory.culture => 'category.culture'.tr,
        MarketCategory.weather => 'category.weather'.tr,
        null => market.category,
      };
}

/// "▲ 3": the change in chance in whole percentage points, read out in
/// words, never shown by colour alone.
class ChangeLabel extends StatelessWidget {
  const ChangeLabel({required this.change, this.color, super.key});

  /// In ten-thousandths, as `MarketSummary.chanceChange`.
  final int change;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final points = Formatters.changePoints(change);
    if (points == 0) return const SizedBox.shrink();
    final params = <String, String>{'points': '${points.abs()}'};
    final up = points > 0;
    final text = (up ? 'market.change_up' : 'market.change_down').trParams(
      params,
    );
    return Semantics(
      label: (up ? 'market.change_up_label' : 'market.change_down_label')
          .trParams(params),
      excludeSemantics: true,
      child: Text(
        text,
        style: AppTypography.caption.copyWith(
          color: color ?? Theme.of(context).colorScheme.onSurfaceVariant,
          fontWeight: AppTypography.bold,
        ),
      ),
    );
  }
}

class MarketCategoryLabel extends StatelessWidget {
  const MarketCategoryLabel(this.market, {this.inverse = false, super.key});
  final MarketSummary market;
  final bool inverse;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final category = market.knownCategory;
    final tone = inverse
        ? colors.onPrimary
        : switch (category) {
            MarketCategory.culture => colors.tertiary,
            MarketCategory.crypto => colors.error,
            _ => colors.secondary,
          };
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconTile(CategoryChips.icon(category), color: tone, size: 28),
        const SizedBox(width: AppSpacing.s8),
        Flexible(
          child: Text(
            MarketCard.categoryLabel(market),
            style: AppTypography.caption.copyWith(
              color: tone,
              fontWeight: AppTypography.bold,
            ),
          ),
        ),
      ],
    );
  }
}

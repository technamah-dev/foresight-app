import 'package:flutter/material.dart';
import 'package:foresight/app/formatters.dart';
import 'package:foresight/app/theme/app_spacing.dart';
import 'package:foresight/app/theme/app_typography.dart';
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
    final muted = theme.colorScheme.onSurfaceVariant;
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
    // The card merges its children into one node: screen readers hear the
    // whole market, prices included, as a single button.
    return Card(
      child: Semantics(
        button: true,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.all(
              featured ? AppSpacing.cardPadding : AppSpacing.cardPaddingDense,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Wrap(
                  spacing: AppSpacing.s8,
                  children: <Widget>[
                    Text(
                      categoryLabel(market),
                      style: AppTypography.caption.copyWith(color: muted),
                    ),
                    if (status != null)
                      Text(
                        status.tr,
                        style: AppTypography.badge.copyWith(
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.s6),
                Text(
                  market.title,
                  style: featured
                      ? theme.textTheme.titleLarge
                      : theme.textTheme.titleSmall,
                ),
                const SizedBox(height: AppSpacing.s10),
                Wrap(
                  spacing: AppSpacing.s8,
                  runSpacing: AppSpacing.s8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    if (chance != null)
                      Text(
                        'market.chance'.trParams(<String, String>{
                          'percent': Formatters.chance(chance),
                        }),
                        style: featured
                            ? theme.textTheme.headlineSmall
                            : theme.textTheme.titleMedium,
                      ),
                    if (change != null) ChangeLabel(change: change),
                  ],
                ),
                const SizedBox(height: AppSpacing.s10),
                Wrap(
                  spacing: AppSpacing.s8,
                  runSpacing: AppSpacing.s8,
                  children: <Widget>[
                    PricePill(side: MarketSide.yes, price: market.yesAsk),
                    PricePill(side: MarketSide.no, price: market.noAsk),
                  ],
                ),
                if (details.isNotEmpty) ...<Widget>[
                  const SizedBox(height: AppSpacing.s10),
                  Text(
                    details.join(' · '),
                    style: AppTypography.caption.copyWith(color: muted),
                  ),
                ],
              ],
            ),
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
  const ChangeLabel({required this.change, super.key});

  /// In ten-thousandths, as `MarketSummary.chanceChange`.
  final int change;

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
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          fontWeight: AppTypography.bold,
        ),
      ),
    );
  }
}

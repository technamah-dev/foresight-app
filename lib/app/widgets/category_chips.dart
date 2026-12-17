import 'package:flutter/material.dart';
import 'package:foresight/app/theme/app_spacing.dart';
import 'package:foresight/data/models/market.dart';
import 'package:get/get.dart';

/// All, then each Phase 1 category, in one scrolling row. Null is All.
class CategoryChips extends StatelessWidget {
  /// A filter: [selected] shows as chosen, and only a new choice reports.
  const CategoryChips({
    required this.selected,
    required this.onSelected,
    super.key,
  }) : _links = false;

  /// Shortcuts that open something, as on Home: no chip shows as chosen,
  /// and every tap reports, All included.
  const CategoryChips.links({required this.onSelected, super.key})
    : selected = null,
      _links = true;

  final MarketCategory? selected;
  final ValueChanged<MarketCategory?> onSelected;
  final bool _links;

  static IconData icon(MarketCategory? category) => switch (category) {
    null => Icons.grid_view_rounded,
    MarketCategory.economy => Icons.account_balance_rounded,
    MarketCategory.crypto => Icons.currency_bitcoin_rounded,
    MarketCategory.culture => Icons.movie_creation_outlined,
    MarketCategory.weather => Icons.wb_sunny_outlined,
  };

  static String labelKey(MarketCategory? category) => switch (category) {
    null => 'category.all',
    MarketCategory.economy => 'category.economy',
    MarketCategory.crypto => 'category.crypto',
    MarketCategory.culture => 'category.culture',
    MarketCategory.weather => 'category.weather',
  };

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.screenHorizontal,
      ),
      child: Row(
        children: <Widget>[
          for (final category in <MarketCategory?>[
            null,
            ...MarketCategory.values,
          ])
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.s8),
              child: ChoiceChip(
                avatar: Icon(
                  icon(category),
                  size: 16,
                  color: !_links && category == selected
                      ? colors.onPrimary
                      : colors.secondary,
                ),
                labelPadding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.s4,
                ),
                label: Text(labelKey(category).tr),
                selected: !_links && category == selected,
                showCheckmark: false,
                selectedColor: colors.primary,
                labelStyle: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: !_links && category == selected
                      ? colors.onPrimary
                      : colors.onSurface,
                ),
                onSelected: (_) {
                  if (_links || category != selected) onSelected(category);
                },
              ),
            ),
        ],
      ),
    );
  }
}

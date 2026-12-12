import 'package:flutter/material.dart';
import 'package:foresight/app/theme/app_spacing.dart';
import 'package:foresight/data/models/market.dart';
import 'package:get/get.dart';

/// All, then each Phase 1 category, in one scrolling row. Null is All.
class CategoryChips extends StatelessWidget {
  const CategoryChips({
    required this.selected,
    required this.onSelected,
    super.key,
  });

  final MarketCategory? selected;
  final ValueChanged<MarketCategory?> onSelected;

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
                label: Text(labelKey(category).tr),
                selected: category == selected,
                showCheckmark: false,
                selectedColor: colors.primary,
                labelStyle: TextStyle(
                  color: category == selected
                      ? colors.onPrimary
                      : colors.onSurface,
                ),
                onSelected: (_) {
                  if (category != selected) onSelected(category);
                },
              ),
            ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:foresight/app/theme/semantic_colors.dart';
import 'package:foresight/data/models/market.dart';
import 'package:get/get.dart';

/// Picks the side to trade: Yes or No. The selected side takes its own
/// colours and a check mark, so the choice never rests on colour alone.
/// Reports only a change of side.
class SideToggle extends StatelessWidget {
  const SideToggle({required this.side, required this.onChanged, super.key});

  final MarketSide side;

  /// Null disables the toggle, e.g. while an order is being sent.
  final ValueChanged<MarketSide>? onChanged;

  /// "Yes" or "No".
  static String label(MarketSide side) => switch (side) {
    MarketSide.yes => 'market.yes'.tr,
    MarketSide.no => 'market.no'.tr,
  };

  @override
  Widget build(BuildContext context) {
    final colors = SemanticColors.of(context);
    final (foreground, background) = switch (side) {
      MarketSide.yes => (colors.yes, colors.yesContainer),
      MarketSide.no => (colors.no, colors.noContainer),
    };
    final onChanged = this.onChanged;
    return SegmentedButton<MarketSide>(
      segments: <ButtonSegment<MarketSide>>[
        ButtonSegment<MarketSide>(
          value: MarketSide.yes,
          label: Text(label(MarketSide.yes)),
        ),
        ButtonSegment<MarketSide>(
          value: MarketSide.no,
          label: Text(label(MarketSide.no)),
        ),
      ],
      selected: <MarketSide>{side},
      onSelectionChanged: onChanged == null
          ? null
          : (selection) {
              final picked = selection.single;
              if (picked != side) onChanged(picked);
            },
      expandedInsets: EdgeInsets.zero,
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll<Size>(Size(0, 48)),
        // 16 bold: large text, so the No pair (4.48:1) meets contrast.
        textStyle: WidgetStatePropertyAll<TextStyle?>(
          Theme.of(context).textTheme.labelLarge,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? foreground : null,
        ),
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? background : null,
        ),
        iconColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? foreground : null,
        ),
      ),
    );
  }
}

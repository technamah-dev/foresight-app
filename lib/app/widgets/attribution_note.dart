import 'package:flutter/material.dart';
import 'package:foresight/app/theme/app_typography.dart';
import 'package:get/get.dart';

/// The credit the Kalshi data licence requires on every screen that shows
/// Kalshi data (§7b(i), Sprint 23 spec F1-1). It shows the attribution text
/// from `GET /config` when the backend sends one, since Kalshi may give other
/// wording, and otherwise "Powered by Kalshi Research". It's never blank.
class AttributionNote extends StatelessWidget {
  const AttributionNote({this.text, super.key});

  final String? text;

  @override
  Widget build(BuildContext context) {
    final custom = text?.trim();
    final shown = custom == null || custom.isEmpty
        ? 'common.powered_by'.tr
        : custom;
    // Its own node, so a screen reader never reads it as part of a
    // neighbouring card or button.
    return Semantics(
      container: true,
      child: Text(
        shown,
        style: AppTypography.caption.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

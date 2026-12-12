import 'package:flutter/material.dart';
import 'package:foresight/app/theme/app_typography.dart';

/// The data attribution from `GET /config`, under market data. The app never
/// writes its own (Sprint 3 spec, S3-3): with no text it shows nothing.
class AttributionNote extends StatelessWidget {
  const AttributionNote({required this.text, super.key});

  final String? text;

  @override
  Widget build(BuildContext context) {
    final text = this.text;
    if (text == null || text.trim().isEmpty) return const SizedBox.shrink();
    return Text(
      text,
      style: AppTypography.caption.copyWith(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    );
  }
}

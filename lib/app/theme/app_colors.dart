import 'dart:ui' show Color;

/// Raw colour tokens, copied from the "Design tokens" table in
/// docs/Foresight_Project_Context.md.
///
/// Widgets never read these directly: they read `Theme.of(context).colorScheme`
/// and `SemanticColors`, so that a dark palette can be swapped in later.
abstract final class AppColors {
  // Ink (text and selected tabs).
  static const Color ink = Color(0xFF0F172A);

  // Text and icons on ink, Yes and Pro fills (the wireframes use #FFFFFF).
  static const Color white = Color(0xFFFFFFFF);

  // Surfaces.
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceSubtle = Color(0xFFF4F6FC);
  static const Color surfaceMuted = Color(0xFFE9EEFA);

  // Muted text.
  static const Color textMuted = Color(0xFF55647C);
  static const Color textSecondary = Color(0xFF475569);

  // Borders.
  static const Color border = Color(0xFFE2E8F0);
  static const Color borderStrong = Color(0xFF7987A2);

  // Semantic pairs: foreground on container.
  static const Color yes = Color(0xFF1D4ED8);
  static const Color yesContainer = Color(0xFFE0E9FF);
  static const Color no = Color(0xFFC1400C);
  static const Color noContainer = Color(0xFFFFEBDD);
  static const Color pro = Color(0xFF5B21B6);
  static const Color proContainer = Color(0xFFF1ECFF);
  static const Color proContainerSubtle = Color(0xFFF6F2FF);
  static const Color warning = Color(0xFF9A3412);
  static const Color warningContainer = Color(0xFFFFF1E8);
}

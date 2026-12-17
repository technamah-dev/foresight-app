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

/// Dark partners of [AppColors], approved by the owner on 2026-12-17 (Sprint
/// 22 spec D0). Every text pairing meets WCAG AA (4.5:1) and every outline
/// 3:1 on the dark surfaces.
abstract final class AppDarkColors {
  // Text and the selected fill.
  static const Color ink = Color(0xFFF1F5F9);
  static const Color selected = Color(0xFFE2E8F0);

  // Text on the selected fill, and on Yes, No, Pro and warning fills.
  static const Color onFill = Color(0xFF0B1120);

  // Surfaces: the scaffold, cards and sheets, muted fills.
  static const Color background = Color(0xFF0F172A);
  static const Color surface = Color(0xFF162033);
  static const Color surfaceMuted = Color(0xFF1E293B);

  // Muted text.
  static const Color textMuted = Color(0xFF94A3B8);
  static const Color textSecondary = Color(0xFFCBD5E1);

  // Borders.
  static const Color border = Color(0xFF263449);
  static const Color borderStrong = Color(0xFF6B7A93);

  // Semantic pairs: foreground on container.
  static const Color yes = Color(0xFF8AB4FF);
  static const Color yesContainer = Color(0xFF1A2A55);
  static const Color no = Color(0xFFFF9F6E);
  static const Color noContainer = Color(0xFF3F2114);
  static const Color pro = Color(0xFFC7B5FF);
  static const Color proContainer = Color(0xFF2C2150);
  static const Color proContainerSubtle = Color(0xFF221A40);
  static const Color warning = Color(0xFFFDBA8C);
  static const Color warningContainer = Color(0xFF3A1E12);
}

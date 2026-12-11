/// Spacing scale, measured from the wireframes: every `gap`, `padding` and
/// `margin` value on the 21 phone screens is one of these steps (uses: 4 ×13,
/// 6 ×41, 8 ×23, 10 ×74, 12 ×26, 14 ×60, 16 ×49, 20 ×23, 24 ×39). The only
/// other values are 2 (×2) and 18 (×3, the bottom inset of the tab bar).
abstract final class AppSpacing {
  static const double s4 = 4;
  static const double s6 = 6;
  static const double s8 = 8;
  static const double s10 = 10;
  static const double s12 = 12;
  static const double s14 = 14;
  static const double s16 = 16;
  static const double s20 = 20;
  static const double s24 = 24;

  // Screen body: `padding: 24px 20px` with a 16 gap between sections.
  static const double screenHorizontal = s20;
  static const double screenVertical = s24;
  static const double sectionGap = s16;

  // Cards: `padding: 16px` (×22), dense list cards 14 (×20); the most common
  // gap between items in a row or column is 10 (×36).
  static const double cardPadding = s16;
  static const double cardPaddingDense = s14;
  static const double itemGap = s10;
}

/// Corner radii from the design tokens table. Text fields are not in the
/// table: the wireframes draw them with the card radius.
abstract final class AppRadius {
  static const double card = 14;
  static const double button = 12;
  static const double pill = 999;
  static const double input = card;
}

/// Control sizes. The tokens table gives "button height 52–54; touch targets
/// 44 minimum"; the 21 screens use 52 for every full-width button (×25) and
/// 44 × 44 for icon buttons (×28). Text fields measure 56 (×4).
abstract final class AppSizes {
  static const double buttonHeight = 52;
  static const double minTouchTarget = 44;
  static const double inputHeight = 56;
}

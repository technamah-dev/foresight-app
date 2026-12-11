import 'package:flutter/material.dart';

/// Type scale, measured from the inline CSS of the 21 phone screens of the
/// wireframes (size / weight / line height, with the number of text runs):
///
/// | Role           | Wireframe            | Used for                        |
/// | -------------- | -------------------- | ------------------------------- |
/// | displayLarge   | 56 / 800 (2)         | hero amounts                    |
/// | displayMedium  | 38 / 700 / 1.1 (1)   | welcome headline                |
/// | displaySmall   | 34 / 800 (1)         | portfolio value; also 32 / 800  |
/// | headlineLarge  | 30 / 700 / 1.2 (1)   | paywall headline                |
/// | headlineMedium | 26 / 700 / 1.2 (12)  | screen titles; also 26 / 800    |
/// | headlineSmall  | 22 / 700 / 1.2 (1)   | market question; also 22 and    |
/// |                |                      | 24 / 800 figures (6)            |
/// | titleLarge     | 20 / 700 / 1.3 (1)   | question in a card; also 18 (2) |
/// | titleMedium    | 16 / 700 (45)        | bar titles, section headings,   |
/// |                |                      | key figures; also 16 / 800 (3)  |
/// | titleSmall     | 14 / 700 (24)        | figures, alert titles; also     |
/// |                |                      | 14 / 600 / 1.35 list titles (14)|
/// | bodyLarge      | 16 / 400 / 1.5 (3)   | lead copy, field input; also    |
/// |                |                      | 15 / 400 (11) and 15 / 500 (8)  |
/// | bodyMedium     | 14 / 400 / 1.45 (27) | body copy                       |
/// | bodySmall      | 13 / 400 / 1.45 (60) | supporting text                 |
/// | labelLarge     | 16 / 700 (25)        | buttons                         |
/// | labelMedium    | 13 / 600 / 1 (27)    | filter pills, field labels      |
/// | labelSmall     | 11 / 600 / 1 (12)    | tab bar labels                  |
/// | caption        | 12 / 400 / 1.45 (26) | dates, legal notes              |
/// | badge          | 12 / 700 / 1 (15)    | Yes / No price pills, PRO tag   |
///
/// Where the CSS leaves the line height at `normal`, 1.2 is used (Inter's own
/// line height is about 1.21). Negative letter spacing is the CSS `em` value
/// times the font size. "also" marks sizes folded into the nearest role.
///
/// Every style sets fontSize, fontWeight, height AND letterSpacing: anything
/// left null is filled in by the Material "englishLike2021" geometry when the
/// theme is read through `Theme.of(context)` (bodyLarge would get 0.5).
abstract final class AppTypography {
  static const String fontFamily = 'Inter';

  static const FontWeight regular = FontWeight.w400;
  static const FontWeight medium = FontWeight.w500;
  static const FontWeight semiBold = FontWeight.w600;
  static const FontWeight bold = FontWeight.w700;
  static const FontWeight extraBold = FontWeight.w800;

  static const TextTheme textTheme = TextTheme(
    displayLarge: TextStyle(
      fontSize: 56,
      fontWeight: extraBold,
      height: 1.2,
      letterSpacing: -1.68,
    ),
    displayMedium: TextStyle(
      fontSize: 38,
      fontWeight: bold,
      height: 1.1,
      letterSpacing: -0.76,
    ),
    displaySmall: TextStyle(
      fontSize: 34,
      fontWeight: extraBold,
      height: 1.2,
      letterSpacing: 0,
    ),
    headlineLarge: TextStyle(
      fontSize: 30,
      fontWeight: bold,
      height: 1.2,
      letterSpacing: -0.3,
    ),
    headlineMedium: TextStyle(
      fontSize: 26,
      fontWeight: bold,
      height: 1.2,
      letterSpacing: -0.26,
    ),
    headlineSmall: TextStyle(
      fontSize: 22,
      fontWeight: bold,
      height: 1.2,
      letterSpacing: -0.22,
    ),
    titleLarge: TextStyle(
      fontSize: 20,
      fontWeight: bold,
      height: 1.3,
      letterSpacing: 0,
    ),
    titleMedium: TextStyle(
      fontSize: 16,
      fontWeight: bold,
      height: 1.2,
      letterSpacing: 0,
    ),
    titleSmall: TextStyle(
      fontSize: 14,
      fontWeight: bold,
      height: 1.35,
      letterSpacing: 0,
    ),
    bodyLarge: TextStyle(
      fontSize: 16,
      fontWeight: regular,
      height: 1.5,
      letterSpacing: 0,
    ),
    bodyMedium: TextStyle(
      fontSize: 14,
      fontWeight: regular,
      height: 1.45,
      letterSpacing: 0,
    ),
    bodySmall: TextStyle(
      fontSize: 13,
      fontWeight: regular,
      height: 1.45,
      letterSpacing: 0,
    ),
    // Buttons use labelLarge by default.
    labelLarge: TextStyle(
      fontSize: 16,
      fontWeight: bold,
      height: 1.2,
      letterSpacing: 0,
    ),
    labelMedium: TextStyle(
      fontSize: 13,
      fontWeight: semiBold,
      height: 1,
      letterSpacing: 0,
    ),
    labelSmall: TextStyle(
      fontSize: 11,
      fontWeight: semiBold,
      height: 1,
      letterSpacing: 0,
    ),
  );

  // The two frequent wireframe styles that have no TextTheme role. They carry
  // no colour, so `Text(..., style: AppTypography.caption)` still takes it
  // from the ambient DefaultTextStyle.
  static const TextStyle caption = TextStyle(
    fontFamily: fontFamily,
    fontSize: 12,
    fontWeight: regular,
    height: 1.45,
    letterSpacing: 0,
  );
  static const TextStyle badge = TextStyle(
    fontFamily: fontFamily,
    fontSize: 12,
    fontWeight: bold,
    height: 1,
    letterSpacing: 0,
  );
}

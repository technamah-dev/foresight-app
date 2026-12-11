import 'package:flutter/material.dart';
import 'package:foresight/app/theme/app_colors.dart';
import 'package:foresight/app/theme/app_spacing.dart';
import 'package:foresight/app/theme/app_typography.dart';
import 'package:foresight/app/theme/semantic_colors.dart';

abstract final class AppTheme {
  /// `static final`, not a getter: `Theme.of` memoizes the localized theme by
  /// the identity of this object (ThemeData.localize), so it is built once.
  static final ThemeData light = _build(
    colorScheme: lightColorScheme,
    semanticColors: SemanticColors.light,
  );

  /// The unnamed [ColorScheme] constructor is used on purpose: it is `const`,
  /// takes every role explicitly and generates nothing. Roles left out would
  /// collapse onto a base role instead of getting Material defaults, so every
  /// role is set.
  ///
  /// The tokens have no error colour: the error roles reuse the
  /// warning / blocked pair.
  static const ColorScheme lightColorScheme = ColorScheme(
    brightness: Brightness.light,
    primary: AppColors.ink,
    onPrimary: AppColors.white,
    primaryContainer: AppColors.surfaceMuted,
    onPrimaryContainer: AppColors.ink,
    secondary: AppColors.yes,
    onSecondary: AppColors.white,
    secondaryContainer: AppColors.yesContainer,
    onSecondaryContainer: AppColors.yes,
    tertiary: AppColors.pro,
    onTertiary: AppColors.white,
    tertiaryContainer: AppColors.proContainer,
    onTertiaryContainer: AppColors.pro,
    error: AppColors.warning,
    onError: AppColors.white,
    errorContainer: AppColors.warningContainer,
    onErrorContainer: AppColors.warning,
    surface: AppColors.surface,
    onSurface: AppColors.ink,
    onSurfaceVariant: AppColors.textSecondary,
    surfaceDim: AppColors.surfaceMuted,
    surfaceBright: AppColors.surface,
    surfaceContainerLowest: AppColors.surface,
    surfaceContainerLow: AppColors.surface,
    surfaceContainer: AppColors.surfaceSubtle,
    surfaceContainerHigh: AppColors.surfaceMuted,
    surfaceContainerHighest: AppColors.surfaceMuted,
    outline: AppColors.borderStrong,
    outlineVariant: AppColors.border,
    inverseSurface: AppColors.ink,
    onInverseSurface: AppColors.white,
    inversePrimary: AppColors.yesContainer,
    surfaceTint: AppColors.ink,
  );

  static ThemeData _build({
    required ColorScheme colorScheme,
    required SemanticColors semanticColors,
  }) {
    const buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(AppRadius.button)),
    );
    // 52 high, intrinsic width. Full-width calls to action wrap the button in
    // `SizedBox(width: double.infinity)`.
    const buttonMinimumSize = Size(64, AppSizes.buttonHeight);
    const buttonPadding = EdgeInsets.symmetric(
      horizontal: AppSpacing.screenHorizontal,
    );
    const inputRadius = BorderRadius.all(Radius.circular(AppRadius.input));

    return ThemeData(
      colorScheme: colorScheme,
      // Applied to the default text themes before `textTheme` is merged on
      // top, so every style gets the family. Inter is not bundled yet (see
      // assets/fonts/README.md): until it is, the platform font is used.
      fontFamily: AppTypography.fontFamily,
      textTheme: AppTypography.textTheme,
      // Pinned so that the 52 px minimum is not reduced on desktop, where the
      // default density is `compact` (-8 px).
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      extensions: <ThemeExtension<dynamic>>[semanticColors],
      appBarTheme: AppBarThemeData(
        backgroundColor: colorScheme.surface,
        foregroundColor: colorScheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: buttonMinimumSize,
          padding: buttonPadding,
          shape: buttonShape,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: colorScheme.onSurface,
          minimumSize: buttonMinimumSize,
          padding: buttonPadding,
          shape: buttonShape,
          side: BorderSide(color: colorScheme.outline),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          // 44 px visual height; the tap area is still padded to 48.
          minimumSize: const Size(
            AppSizes.minTouchTarget,
            AppSizes.minTouchTarget,
          ),
          shape: buttonShape,
        ),
      ),
      cardTheme: CardThemeData(
        color: colorScheme.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(AppRadius.card)),
          side: BorderSide(color: colorScheme.outlineVariant),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: colorScheme.outlineVariant,
        thickness: 1,
        space: 1,
      ),
      // Wireframe fields: white, 1 px #CBD5E1 border, radius 14, 14 px side
      // padding, 56 high (16 px text at 1.5 line height + 2 x 16).
      inputDecorationTheme: InputDecorationThemeData(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s14,
          vertical: AppSpacing.s16,
        ),
        border: OutlineInputBorder(
          borderRadius: inputRadius,
          borderSide: BorderSide(color: colorScheme.outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: inputRadius,
          borderSide: BorderSide(color: colorScheme.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: inputRadius,
          borderSide: BorderSide(color: colorScheme.primary, width: 2),
        ),
      ),
    );
  }
}

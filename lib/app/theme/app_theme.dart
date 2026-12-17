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

  /// The owner-approved dark palette (Sprint 22 spec D0), for when the phone
  /// is in dark mode.
  static final ThemeData dark = _build(
    colorScheme: darkColorScheme,
    semanticColors: SemanticColors.dark,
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

  /// The same roles as [lightColorScheme], from [AppDarkColors]. Cards and
  /// sheets ([ColorScheme.surface]) sit one step lighter than the scaffold
  /// ([ColorScheme.surfaceContainer]), as white cards sit on the light grey.
  static const ColorScheme darkColorScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: AppDarkColors.selected,
    onPrimary: AppDarkColors.background,
    primaryContainer: AppDarkColors.surfaceMuted,
    onPrimaryContainer: AppDarkColors.ink,
    secondary: AppDarkColors.yes,
    onSecondary: AppDarkColors.onFill,
    secondaryContainer: AppDarkColors.yesContainer,
    onSecondaryContainer: AppDarkColors.yes,
    tertiary: AppDarkColors.pro,
    onTertiary: AppDarkColors.onFill,
    tertiaryContainer: AppDarkColors.proContainer,
    onTertiaryContainer: AppDarkColors.pro,
    error: AppDarkColors.warning,
    onError: AppDarkColors.onFill,
    errorContainer: AppDarkColors.warningContainer,
    onErrorContainer: AppDarkColors.warning,
    surface: AppDarkColors.surface,
    onSurface: AppDarkColors.ink,
    onSurfaceVariant: AppDarkColors.textSecondary,
    surfaceDim: AppDarkColors.background,
    surfaceBright: AppDarkColors.surfaceMuted,
    surfaceContainerLowest: AppDarkColors.surface,
    surfaceContainerLow: AppDarkColors.surface,
    surfaceContainer: AppDarkColors.background,
    surfaceContainerHigh: AppDarkColors.surfaceMuted,
    surfaceContainerHighest: AppDarkColors.surfaceMuted,
    outline: AppDarkColors.borderStrong,
    outlineVariant: AppDarkColors.border,
    inverseSurface: AppDarkColors.ink,
    onInverseSurface: AppDarkColors.background,
    inversePrimary: AppColors.yes,
    surfaceTint: AppDarkColors.selected,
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
    // The vertical padding only shows when a label wraps at large text
    // sizes; a one-line label stays within the 52 px minimum.
    const buttonPadding = EdgeInsets.symmetric(
      horizontal: AppSpacing.screenHorizontal,
      vertical: AppSpacing.s8,
    );
    const inputRadius = BorderRadius.all(Radius.circular(AppRadius.input));

    return ThemeData(
      colorScheme: colorScheme,
      scaffoldBackgroundColor: colorScheme.surfaceContainer,
      fontFamily: AppTypography.fontFamily,
      textTheme: AppTypography.textTheme,
      // Pinned so that the 52 px minimum is not reduced on desktop, where the
      // default density is `compact` (-8 px).
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      extensions: <ThemeExtension<dynamic>>[semanticColors],
      appBarTheme: AppBarThemeData(
        backgroundColor: colorScheme.surfaceContainer,
        titleSpacing: AppSpacing.screenHorizontal,
        titleTextStyle: AppTypography.textTheme.titleLarge?.copyWith(
          fontFamily: AppTypography.fontFamily,
          color: colorScheme.onSurface,
          fontWeight: AppTypography.extraBold,
          letterSpacing: -0.65,
        ),
        foregroundColor: colorScheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 72,
        backgroundColor: colorScheme.surface,
        elevation: 0,
        indicatorColor: colorScheme.secondary,
        indicatorShape: const StadiumBorder(),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => AppTypography.textTheme.labelSmall?.copyWith(
            fontFamily: AppTypography.fontFamily,
            fontWeight: FontWeight.w700,
            color: states.contains(WidgetState.selected)
                ? colorScheme.secondary
                : colorScheme.onSurfaceVariant,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: 23,
            color: states.contains(WidgetState.selected)
                ? colorScheme.onSecondary
                : colorScheme.onSurfaceVariant,
          ),
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: colorScheme.secondary,
        titleTextStyle: AppTypography.textTheme.titleSmall?.copyWith(
          fontFamily: AppTypography.fontFamily,
          color: colorScheme.onSurface,
        ),
        subtitleTextStyle: AppTypography.textTheme.bodySmall?.copyWith(
          fontFamily: AppTypography.fontFamily,
          color: colorScheme.onSurfaceVariant,
        ),
        shape: const RoundedRectangleBorder(borderRadius: inputRadius),
      ),
      chipTheme: ChipThemeData(
        shape: const StadiumBorder(),
        backgroundColor: colorScheme.surface,
        side: BorderSide(color: colorScheme.outlineVariant),
        labelStyle: AppTypography.textTheme.labelMedium?.copyWith(
          color: colorScheme.onSurface,
          fontFamily: AppTypography.fontFamily,
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          backgroundColor: colorScheme.surface,
          foregroundColor: colorScheme.onSurfaceVariant,
          selectedBackgroundColor: colorScheme.primary,
          selectedForegroundColor: colorScheme.onPrimary,
          side: BorderSide(color: colorScheme.outlineVariant),
          shape: buttonShape,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: colorScheme.secondary,
          foregroundColor: colorScheme.onSecondary,
          minimumSize: buttonMinimumSize,
          padding: buttonPadding,
          shape: buttonShape,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: colorScheme.surface,
          foregroundColor: colorScheme.onSurface,
          minimumSize: buttonMinimumSize,
          padding: buttonPadding,
          shape: buttonShape,
          side: BorderSide(color: colorScheme.outline),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: colorScheme.secondary,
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
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: colorScheme.surface,
        prefixIconColor: colorScheme.secondary,
        floatingLabelStyle: TextStyle(color: colorScheme.secondary),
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
          borderSide: BorderSide(color: colorScheme.secondary, width: 2),
        ),
      ),
    );
  }
}

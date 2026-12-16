import 'dart:ui' show Color;

import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/theme/app_colors.dart';
import 'package:foresight/app/theme/app_theme.dart';
import 'package:foresight/app/widgets/brand.dart';

import 'wcag.dart';

typedef _Pair = (Color foreground, Color background);

/// Token pairs meant to carry text (foreground on background).
const Map<String, _Pair> _textPairs = <String, _Pair>{
  'ink on surface': (AppColors.ink, AppColors.surface),
  'ink on surfaceSubtle': (AppColors.ink, AppColors.surfaceSubtle),
  'ink on surfaceMuted': (AppColors.ink, AppColors.surfaceMuted),
  'textSecondary on surface': (AppColors.textSecondary, AppColors.surface),
  'textSecondary on surfaceSubtle': (
    AppColors.textSecondary,
    AppColors.surfaceSubtle,
  ),
  'textSecondary on surfaceMuted': (
    AppColors.textSecondary,
    AppColors.surfaceMuted,
  ),
  'textMuted on surface': (AppColors.textMuted, AppColors.surface),
  'textMuted on surfaceSubtle': (AppColors.textMuted, AppColors.surfaceSubtle),
  'textMuted on surfaceMuted': (AppColors.textMuted, AppColors.surfaceMuted),
  'white on ink': (AppColors.white, AppColors.ink),
  'white on yes': (AppColors.white, AppColors.yes),
  'white on pro': (AppColors.white, AppColors.pro),
  'white on warning': (AppColors.white, AppColors.warning),
  'yes on yesContainer': (AppColors.yes, AppColors.yesContainer),
  'yes on surface': (AppColors.yes, AppColors.surface),
  'no on noContainer': (AppColors.no, AppColors.noContainer),
  'no on surface': (AppColors.no, AppColors.surface),
  'pro on proContainer': (AppColors.pro, AppColors.proContainer),
  'pro on proContainerSubtle': (AppColors.pro, AppColors.proContainerSubtle),
  'pro on surface': (AppColors.pro, AppColors.surface),
  'warning on warningContainer': (
    AppColors.warning,
    AppColors.warningContainer,
  ),
};

void main() {
  test('control outlines contrast with the field and surrounding canvas', () {
    const scheme = AppTheme.lightColorScheme;
    for (final surface in [
      scheme.surface,
      scheme.surfaceContainer,
      scheme.surfaceContainerHighest,
    ]) {
      expect(contrastRatio(scheme.outline, surface), greaterThanOrEqualTo(3));
    }
  });

  test('Spotlight text stays legible even over the brightest contours', () {
    const scheme = AppTheme.lightColorScheme;
    for (final stop in Spotlight.stops(scheme)) {
      final highlight = Color.alphaBlend(
        scheme.onPrimary.withValues(alpha: Spotlight.contourOpacity),
        stop,
      );
      for (final fg in [scheme.onPrimary, scheme.secondaryContainer]) {
        expect(
          contrastRatio(fg, highlight),
          greaterThanOrEqualTo(wcagAaNormalText),
        );
      }
    }
  });

  test('contrastRatio matches the WCAG reference values', () {
    const black = Color(0xFF000000);
    const white = Color(0xFFFFFFFF);

    expect(contrastRatio(black, white), closeTo(21, 1e-9));
    expect(contrastRatio(white, black), closeTo(21, 1e-9));
    expect(contrastRatio(white, white), closeTo(1, 1e-9));
    // #767676 on white is the well known "just passes AA" grey.
    expect(contrastRatio(const Color(0xFF767676), white), closeTo(4.54, 0.005));
  });

  test('all text token pairs meet WCAG AA for normal text', () {
    for (final MapEntry(key: name, value: (fg, bg)) in _textPairs.entries) {
      expect(
        contrastRatio(fg, bg),
        greaterThanOrEqualTo(wcagAaNormalText),
        reason: name,
      );
    }
  });

  test('ColorScheme on-roles meet WCAG AA on their roles', () {
    const s = AppTheme.lightColorScheme;
    final pairs = <String, _Pair>{
      'onPrimary/primary': (s.onPrimary, s.primary),
      'onPrimaryContainer/primaryContainer': (
        s.onPrimaryContainer,
        s.primaryContainer,
      ),
      'onSecondary/secondary': (s.onSecondary, s.secondary),
      'onSecondaryContainer/secondaryContainer': (
        s.onSecondaryContainer,
        s.secondaryContainer,
      ),
      'onTertiary/tertiary': (s.onTertiary, s.tertiary),
      'onTertiaryContainer/tertiaryContainer': (
        s.onTertiaryContainer,
        s.tertiaryContainer,
      ),
      'onError/error': (s.onError, s.error),
      'onErrorContainer/errorContainer': (s.onErrorContainer, s.errorContainer),
      'onSurface/surface': (s.onSurface, s.surface),
      'onInverseSurface/inverseSurface': (s.onInverseSurface, s.inverseSurface),
    };
    final surfaces = <String, Color>{
      'surface': s.surface,
      'surfaceDim': s.surfaceDim,
      'surfaceBright': s.surfaceBright,
      'surfaceContainerLowest': s.surfaceContainerLowest,
      'surfaceContainerLow': s.surfaceContainerLow,
      'surfaceContainer': s.surfaceContainer,
      'surfaceContainerHigh': s.surfaceContainerHigh,
      'surfaceContainerHighest': s.surfaceContainerHighest,
    };
    for (final MapEntry(key: name, value: bg) in surfaces.entries) {
      pairs['onSurface/$name'] = (s.onSurface, bg);
      pairs['onSurfaceVariant/$name'] = (s.onSurfaceVariant, bg);
    }

    for (final MapEntry(key: name, value: (fg, bg)) in pairs.entries) {
      expect(
        contrastRatio(fg, bg),
        greaterThanOrEqualTo(wcagAaNormalText),
        reason: name,
      );
    }
  });
}

import 'dart:ui' show Color;

import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/theme/app_colors.dart';
import 'package:foresight/app/theme/app_theme.dart';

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

/// Token defects kept as given (sprint 0 spec, section 3) and reported to the
/// product owner. Each is pinned to its measured ratio, so this test fails
/// when a token is corrected (remove the entry) or when a new pair drops
/// below 4.5:1 (fix the token instead of adding an entry).
const Map<String, double> _knownBelowAa = <String, double>{
  'no on noContainer': 4.48,
  'textMuted on surfaceMuted': 4.34,
};

void main() {
  test('contrastRatio matches the WCAG reference values', () {
    const black = Color(0xFF000000);
    const white = Color(0xFFFFFFFF);

    expect(contrastRatio(black, white), closeTo(21, 1e-9));
    expect(contrastRatio(white, black), closeTo(21, 1e-9));
    expect(contrastRatio(white, white), closeTo(1, 1e-9));
    // #767676 on white is the well known "just passes AA" grey.
    expect(contrastRatio(const Color(0xFF767676), white), closeTo(4.54, 0.005));
  });

  test('text token pairs meet WCAG AA 4.5:1, except the named ones', () {
    final below = <String, double>{};
    for (final MapEntry(key: name, value: (fg, bg)) in _textPairs.entries) {
      final ratio = contrastRatio(fg, bg);
      printOnFailure('$name: ${ratio.toStringAsFixed(2)}:1');
      if (ratio < wcagAaNormalText) {
        below[name] = ratio;
      }
    }

    expect(below.keys.toSet(), _knownBelowAa.keys.toSet());
    for (final MapEntry(key: name, value: ratio) in _knownBelowAa.entries) {
      expect(below[name], closeTo(ratio, 0.005), reason: name);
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

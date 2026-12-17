import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/theme/app_colors.dart';
import 'package:foresight/app/theme/app_theme.dart';
import 'package:foresight/app/theme/semantic_colors.dart';
import 'package:foresight/app/widgets/brand.dart';

import 'wcag.dart';

/// The approved dark palette (Sprint 22 spec D0) and how the theme uses it.
void main() {
  const scheme = AppTheme.darkColorScheme;
  const semantic = SemanticColors.dark;
  final surfaces = <String, Color>{
    'background': scheme.surfaceContainer,
    'card': scheme.surface,
    'muted surface': scheme.surfaceContainerHighest,
  };

  test('text meets WCAG AA on every dark surface', () {
    final texts = <String, Color>{
      'text': scheme.onSurface,
      'secondary text': scheme.onSurfaceVariant,
      'muted text': AppDarkColors.textMuted,
      'yes': semantic.yes,
      'no': semantic.no,
      'pro': semantic.pro,
      'warning': semantic.warning,
    };
    for (final MapEntry(key: surface, value: background) in surfaces.entries) {
      for (final MapEntry(key: text, value: foreground) in texts.entries) {
        expect(
          contrastRatio(foreground, background),
          greaterThanOrEqualTo(wcagAaNormalText),
          reason: '$text on $surface',
        );
      }
    }
  });

  test('each pair meets WCAG AA: foreground on its fill or container', () {
    final pairs = <String, (Color, Color)>{
      'selected fill': (scheme.onPrimary, scheme.primary),
      'yes fill': (scheme.onSecondary, scheme.secondary),
      'no fill': (scheme.onSecondary, semantic.no),
      'pro fill': (scheme.onTertiary, scheme.tertiary),
      'warning fill': (scheme.onError, scheme.error),
      'yes container': (semantic.yes, semantic.yesContainer),
      'no container': (semantic.no, semantic.noContainer),
      'pro container': (semantic.pro, semantic.proContainer),
      'pro subtle': (semantic.pro, semantic.proContainerSubtle),
      'warning container': (semantic.warning, semantic.warningContainer),
      'text on yes container': (scheme.onSurface, semantic.yesContainer),
      'muted container': (scheme.onPrimaryContainer, scheme.primaryContainer),
      'inverse': (scheme.onInverseSurface, scheme.inverseSurface),
    };
    for (final MapEntry(key: name, value: (foreground, background))
        in pairs.entries) {
      expect(
        contrastRatio(foreground, background),
        greaterThanOrEqualTo(wcagAaNormalText),
        reason: name,
      );
    }
  });

  test('outlines are at least 3:1 on every dark surface', () {
    for (final MapEntry(key: surface, value: background) in surfaces.entries) {
      expect(
        contrastRatio(scheme.outline, background),
        greaterThanOrEqualTo(3),
        reason: surface,
      );
    }
  });

  test('cards sit one step lighter than the background', () {
    expect(
      scheme.surface.computeLuminance(),
      greaterThan(scheme.surfaceContainer.computeLuminance()),
    );
    expect(
      scheme.surfaceContainerHighest.computeLuminance(),
      greaterThan(scheme.surface.computeLuminance()),
    );
  });

  test('the dark theme carries the dark scheme and semantic colours', () {
    final theme = AppTheme.dark;
    expect(theme.brightness, Brightness.dark);
    expect(theme.colorScheme, scheme);
    expect(theme.extension<SemanticColors>(), semantic);
    expect(theme.scaffoldBackgroundColor, AppDarkColors.background);
    // The same shapes and sizes as the light theme: only colours change.
    expect(
      theme.filledButtonTheme.style?.minimumSize?.resolve(<WidgetState>{}),
      AppTheme.light.filledButtonTheme.style?.minimumSize?.resolve(
        <WidgetState>{},
      ),
    );
    expect(
      theme.textTheme.bodyMedium?.fontSize,
      AppTheme.light.textTheme.bodyMedium?.fontSize,
    );
  });

  test('semantic colours lerp between light and dark', () {
    expect(SemanticColors.light.lerp(semantic, 1), semantic);
    expect(SemanticColors.light.lerp(semantic, 0), SemanticColors.light);
  });

  testWidgets('brand panels and the mark keep their light colours in dark', (
    tester,
  ) async {
    late ThemeData inside;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: Column(
            children: <Widget>[
              const ForesightMark(),
              Spotlight(
                child: Builder(
                  builder: (context) {
                    inside = Theme.of(context);
                    return const Text('Inside');
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
    expect(inside.brightness, Brightness.light);
    expect(inside.colorScheme, AppTheme.lightColorScheme);
    expect(Spotlight.colors, AppTheme.lightColorScheme);
    final mark = tester.widget<CustomPaint>(
      find.descendant(
        of: find.byType(ForesightMark),
        matching: find.byType(CustomPaint),
      ),
    );
    expect(
      (mark.painter! as ForesightPainter).colors,
      AppTheme.lightColorScheme,
    );
  });
}

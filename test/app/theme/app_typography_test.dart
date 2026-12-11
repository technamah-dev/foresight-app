import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/theme/app_spacing.dart';
import 'package:foresight/app/theme/app_theme.dart';
import 'package:foresight/app/theme/app_typography.dart';

typedef _Spec = (double size, FontWeight weight, double height);

void main() {
  group('AppTypography', () {
    const t = AppTypography.textTheme;
    // Size / weight / line height measured from the wireframes.
    final roles = <String, (TextStyle?, _Spec)>{
      'displayLarge': (t.displayLarge, (56, FontWeight.w800, 1.2)),
      'displayMedium': (t.displayMedium, (38, FontWeight.w700, 1.1)),
      'displaySmall': (t.displaySmall, (34, FontWeight.w800, 1.2)),
      'headlineLarge': (t.headlineLarge, (30, FontWeight.w700, 1.2)),
      'headlineMedium': (t.headlineMedium, (26, FontWeight.w700, 1.2)),
      'headlineSmall': (t.headlineSmall, (22, FontWeight.w700, 1.2)),
      'titleLarge': (t.titleLarge, (20, FontWeight.w700, 1.3)),
      'titleMedium': (t.titleMedium, (16, FontWeight.w700, 1.2)),
      'titleSmall': (t.titleSmall, (14, FontWeight.w700, 1.35)),
      'bodyLarge': (t.bodyLarge, (16, FontWeight.w400, 1.5)),
      'bodyMedium': (t.bodyMedium, (14, FontWeight.w400, 1.45)),
      'bodySmall': (t.bodySmall, (13, FontWeight.w400, 1.45)),
      'labelLarge': (t.labelLarge, (16, FontWeight.w700, 1.2)),
      'labelMedium': (t.labelMedium, (13, FontWeight.w600, 1)),
      'labelSmall': (t.labelSmall, (11, FontWeight.w600, 1)),
      'caption': (AppTypography.caption, (12, FontWeight.w400, 1.45)),
      'badge': (AppTypography.badge, (12, FontWeight.w700, 1)),
    };

    test('every role matches the measured scale', () {
      for (final MapEntry(key: name, value: (style, (size, weight, height)))
          in roles.entries) {
        expect(style, isNotNull, reason: name);
        expect(style!.fontSize, size, reason: name);
        expect(style.fontWeight, weight, reason: name);
        expect(style.height, height, reason: name);
        // Left null, Material's englishLike2021 geometry would fill it in.
        expect(style.letterSpacing, isNotNull, reason: name);
        // Colour comes from the theme, never from the type scale.
        expect(style.color, isNull, reason: name);
      }
    });

    test('weights stay inside the Inter range 400-800', () {
      for (final (style, _) in roles.values) {
        expect(style!.fontWeight!.value, inInclusiveRange(400, 800));
      }
    });

    test('the theme applies Inter and ink to every TextTheme role', () {
      final theme = AppTheme.light;
      final styles = <TextStyle?>[
        theme.textTheme.displayLarge,
        theme.textTheme.headlineMedium,
        theme.textTheme.titleMedium,
        theme.textTheme.bodyMedium,
        theme.textTheme.labelLarge,
        theme.textTheme.labelSmall,
        theme.primaryTextTheme.bodyMedium,
      ];
      for (final style in styles) {
        expect(style!.fontFamily, AppTypography.fontFamily);
      }
      expect(theme.textTheme.bodyMedium!.color, theme.colorScheme.onSurface);
      expect(AppTypography.caption.fontFamily, AppTypography.fontFamily);
      expect(AppTypography.badge.fontFamily, AppTypography.fontFamily);
    });

    testWidgets('Theme.of keeps the measured values', (tester) async {
      late TextTheme localized;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Builder(
            builder: (context) {
              localized = TextTheme.of(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      // englishLike2021 would set 0.5 / 57 here.
      expect(localized.bodyLarge!.letterSpacing, 0);
      expect(localized.displayLarge!.fontSize, 56);
      expect(localized.displayLarge!.letterSpacing, -1.68);
    });
  });

  group('AppSpacing, AppRadius, AppSizes', () {
    test('spacing scale', () {
      expect(
        <double>[
          AppSpacing.s4,
          AppSpacing.s6,
          AppSpacing.s8,
          AppSpacing.s10,
          AppSpacing.s12,
          AppSpacing.s14,
          AppSpacing.s16,
          AppSpacing.s20,
          AppSpacing.s24,
        ],
        <double>[4, 6, 8, 10, 12, 14, 16, 20, 24],
      );
      expect(AppSpacing.screenHorizontal, 20);
      expect(AppSpacing.screenVertical, 24);
      expect(AppSpacing.sectionGap, 16);
      expect(AppSpacing.cardPadding, 16);
      expect(AppSpacing.cardPaddingDense, 14);
      expect(AppSpacing.itemGap, 10);
    });

    test('radii and sizes from the design tokens', () {
      expect(AppRadius.card, 14);
      expect(AppRadius.button, 12);
      expect(AppRadius.pill, 999);
      expect(AppRadius.input, 14);
      expect(AppSizes.buttonHeight, 52);
      expect(AppSizes.minTouchTarget, 44);
      expect(AppSizes.inputHeight, 56);
    });
  });
}

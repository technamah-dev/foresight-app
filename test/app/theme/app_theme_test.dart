import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/theme/app_colors.dart';
import 'package:foresight/app/theme/app_spacing.dart';
import 'package:foresight/app/theme/app_theme.dart';
import 'package:foresight/app/theme/app_typography.dart';
import 'package:foresight/app/theme/semantic_colors.dart';

/// A wireframe-like screen built only from theme values.
class _Sample extends StatelessWidget {
  const _Sample();

  @override
  Widget build(BuildContext context) {
    final text = TextTheme.of(context);
    final semantic = SemanticColors.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Market')),
      body: ListView(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.screenHorizontal,
          vertical: AppSpacing.screenVertical,
        ),
        children: <Widget>[
          Text('Will it rain in Chicago tomorrow?', style: text.headlineMedium),
          const SizedBox(height: AppSpacing.sectionGap),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.cardPadding),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('Chance of Yes', style: text.titleMedium),
                  const SizedBox(height: AppSpacing.s6),
                  Text(
                    'Resolves from the official weather service report.',
                    style: text.bodySmall,
                  ),
                  const SizedBox(height: AppSpacing.itemGap),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: semantic.yesContainer,
                      borderRadius: const BorderRadius.all(
                        Radius.circular(AppRadius.pill),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.s10,
                        vertical: AppSpacing.s6,
                      ),
                      child: Text(
                        'Yes 62%',
                        style: AppTypography.badge.copyWith(
                          color: semantic.yes,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sectionGap),
          const TextField(decoration: InputDecoration(hintText: 'Amount')),
          const SizedBox(height: AppSpacing.sectionGap),
          SizedBox(
            width: double.infinity,
            child: FilledButton(onPressed: () {}, child: const Text('Buy Yes')),
          ),
          const SizedBox(height: AppSpacing.s12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: () {},
              child: const Text('Not now'),
            ),
          ),
          TextButton(onPressed: () {}, child: const Text('Rules')),
        ],
      ),
    );
  }
}

Future<void> _pumpSample(WidgetTester tester) async {
  // Phone frame from the design tokens: 390 x 844 logical pixels.
  tester.view.devicePixelRatio = 3;
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(theme: AppTheme.light, home: const _Sample()),
  );
}

Material _materialOf(WidgetTester tester, Finder finder) =>
    tester.widget<Material>(
      find.descendant(of: finder, matching: find.byType(Material)).first,
    );

void main() {
  const buttonShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(12)),
  );

  group('AppTheme.light', () {
    test('is one light Material 3 theme on the token colour scheme', () {
      final theme = AppTheme.light;

      expect(identical(theme, AppTheme.light), isTrue);
      expect(theme.useMaterial3, isTrue);
      expect(theme.brightness, Brightness.light);
      expect(theme.colorScheme, AppTheme.lightColorScheme);
      expect(theme.scaffoldBackgroundColor, AppColors.surfaceSubtle);
      expect(theme.visualDensity, VisualDensity.standard);
    });

    test('maps the tokens onto the colour scheme roles', () {
      const s = AppTheme.lightColorScheme;

      expect(s.primary, AppColors.ink);
      expect(s.onPrimary, AppColors.white);
      expect(s.secondary, AppColors.yes);
      expect(s.secondaryContainer, AppColors.yesContainer);
      expect(s.tertiary, AppColors.pro);
      expect(s.tertiaryContainer, AppColors.proContainer);
      // No error token: the error roles reuse warning / blocked.
      expect(s.error, AppColors.warning);
      expect(s.errorContainer, AppColors.warningContainer);
      expect(s.onErrorContainer, AppColors.warning);
      expect(s.surface, AppColors.surface);
      expect(s.surfaceContainer, AppColors.surfaceSubtle);
      expect(s.surfaceContainerHighest, AppColors.surfaceMuted);
      expect(s.onSurface, AppColors.ink);
      expect(s.onSurfaceVariant, AppColors.textSecondary);
      expect(s.outline, AppColors.borderStrong);
      expect(s.outlineVariant, AppColors.border);
    });
  });

  group('component geometry', () {
    testWidgets('filled button: 52 high, radius 12, blue, Inter 16/700', (
      tester,
    ) async {
      await _pumpSample(tester);
      final button = find.byType(FilledButton);
      final material = _materialOf(tester, button);

      expect(tester.getSize(button).height, AppSizes.buttonHeight);
      expect(tester.getSize(button).width, 390 - 2 * 20);
      expect(material.shape, buttonShape);
      expect(material.color, AppColors.yes);
      expect(material.textStyle!.color, AppColors.white);
      expect(material.textStyle!.fontFamily, AppTypography.fontFamily);
      expect(material.textStyle!.fontSize, 16);
      expect(material.textStyle!.fontWeight, FontWeight.w700);
    });

    testWidgets('outlined button: 52 high, radius 12, strong border', (
      tester,
    ) async {
      await _pumpSample(tester);
      final button = find.byType(OutlinedButton);

      expect(tester.getSize(button).height, AppSizes.buttonHeight);
      expect(
        _materialOf(tester, button).shape,
        buttonShape.copyWith(
          side: const BorderSide(color: AppColors.borderStrong),
        ),
      );
    });

    testWidgets('text button: 44 visual height inside a 48 tap target', (
      tester,
    ) async {
      await _pumpSample(tester);
      final button = find.byType(TextButton);

      expect(tester.getSize(button).height, 48);
      expect(
        tester
            .getSize(
              find.descendant(of: button, matching: find.byType(Material)),
            )
            .height,
        AppSizes.minTouchTarget,
      );
    });

    testWidgets('card: radius 14, hairline border, flat, white', (
      tester,
    ) async {
      await _pumpSample(tester);
      final material = _materialOf(tester, find.byType(Card));

      expect(
        material.shape,
        const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(14)),
          side: BorderSide(color: AppColors.border),
        ),
      );
      expect(material.elevation, 0);
      expect(material.color, AppColors.surface);
    });

    testWidgets('text field: 56 high with a radius 14 outline', (tester) async {
      await _pumpSample(tester);
      final field = find.byType(TextField);
      final decoration = AppTheme.light.inputDecorationTheme;

      expect(tester.getSize(field).height, AppSizes.inputHeight);
      expect(
        decoration.enabledBorder,
        const OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(14)),
          borderSide: BorderSide(color: AppColors.borderStrong),
        ),
      );
    });

    testWidgets('meets tap target, label and text contrast guidelines', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pumpSample(tester);

      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      handle.dispose();
    });
  });

  testWidgets('lays out without overflow at 200% text scale', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _pumpSample(tester);

    final context = tester.element(find.byType(_Sample));
    expect(MediaQuery.textScalerOf(context).scale(16), 32);
    expect(tester.takeException(), isNull);

    // The bigger text pushes the button below the fold of the lazy list.
    // The text field has a Scrollable of its own: name the list's.
    final list = find
        .descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        )
        .first;
    final button = find.byType(FilledButton);
    await tester.scrollUntilVisible(button, 200, scrollable: list);
    expect(tester.takeException(), isNull);

    // The button keeps 52 px and is at least as tall as its label.
    final label = find.descendant(of: button, matching: find.text('Buy Yes'));
    expect(
      tester.getSize(button).height,
      greaterThanOrEqualTo(AppSizes.buttonHeight),
    );
    expect(
      tester.getSize(button).height,
      greaterThanOrEqualTo(tester.getSize(label).height),
    );

    // Every piece of the sample stays reachable by scrolling.
    await tester.scrollUntilVisible(find.text('Rules'), 200, scrollable: list);
    expect(tester.takeException(), isNull);
  });
}

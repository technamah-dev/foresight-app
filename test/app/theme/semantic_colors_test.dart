import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/theme/app_colors.dart';
import 'package:foresight/app/theme/app_theme.dart';
import 'package:foresight/app/theme/semantic_colors.dart';

void main() {
  const black = Color(0xFF000000);

  test('light maps every pair onto its token', () {
    const s = SemanticColors.light;

    expect(s.yes, AppColors.yes);
    expect(s.yesContainer, AppColors.yesContainer);
    expect(s.no, AppColors.no);
    expect(s.noContainer, AppColors.noContainer);
    expect(s.pro, AppColors.pro);
    expect(s.proContainer, AppColors.proContainer);
    expect(s.proContainerSubtle, AppColors.proContainerSubtle);
    expect(s.warning, AppColors.warning);
    expect(s.warningContainer, AppColors.warningContainer);
  });

  test('is registered on AppTheme.light', () {
    expect(
      AppTheme.light.extension<SemanticColors>(),
      same(SemanticColors.light),
    );
    // ThemeData keys its extensions by ThemeExtension.type.
    expect(AppTheme.light.extensions.keys, <Object>[SemanticColors]);
  });

  testWidgets('SemanticColors.of reads it from the ambient theme', (
    tester,
  ) async {
    late SemanticColors fromContext;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Builder(
          builder: (context) {
            fromContext = SemanticColors.of(context);
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    expect(fromContext, SemanticColors.light);
  });

  test('copyWith replaces only the given colours', () {
    const a = SemanticColors.light;

    expect(a.copyWith(), a);
    expect(a.copyWith().hashCode, a.hashCode);

    final b = a.copyWith(no: black, proContainerSubtle: black);
    expect(b.no, black);
    expect(b.proContainerSubtle, black);
    expect(b.copyWith(no: a.no, proContainerSubtle: a.proContainerSubtle), a);
    expect(b, isNot(a));
  });

  test('lerp interpolates every colour', () {
    const a = SemanticColors.light;
    const b = SemanticColors(
      yes: black,
      yesContainer: black,
      no: black,
      noContainer: black,
      pro: black,
      proContainer: black,
      proContainerSubtle: black,
      warning: black,
      warningContainer: black,
    );

    expect(a.lerp(b, 0), a);
    expect(a.lerp(b, 1), b);
    expect(a.lerp(null, 0.5), same(a));

    final mid = a.lerp(b, 0.5);
    final pairs = <(Color, Color)>[
      (mid.yes, a.yes),
      (mid.yesContainer, a.yesContainer),
      (mid.no, a.no),
      (mid.noContainer, a.noContainer),
      (mid.pro, a.pro),
      (mid.proContainer, a.proContainer),
      (mid.proContainerSubtle, a.proContainerSubtle),
      (mid.warning, a.warning),
      (mid.warningContainer, a.warningContainer),
    ];
    for (final (actual, from) in pairs) {
      expect(actual, isSameColorAs(Color.lerp(from, black, 0.5)!));
    }
  });

  test('ThemeData.lerp lerps the extension', () {
    final dark = SemanticColors.light.copyWith(yes: black);
    final mid = ThemeData.lerp(
      AppTheme.light,
      AppTheme.light.copyWith(extensions: <ThemeExtension<dynamic>>[dark]),
      0.5,
    ).extension<SemanticColors>()!;

    expect(mid.yes, isSameColorAs(Color.lerp(AppColors.yes, black, 0.5)!));
    expect(mid.no, isSameColorAs(AppColors.no));
  });
}

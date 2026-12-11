import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/translations/app_translations.dart';
import 'package:foresight/modules/placeholder/sprint_placeholder_view.dart';
import 'package:get/get.dart';

void main() {
  tearDown(Get.reset);

  Future<void> pumpView(
    WidgetTester tester,
    Widget view, {
    ThemeData? theme,
  }) async {
    await tester.pumpWidget(
      GetMaterialApp(
        theme: theme,
        translations: AppTranslations(),
        locale: AppTranslations.locale,
        fallbackLocale: AppTranslations.fallbackLocale,
        home: view,
      ),
    );
  }

  testWidgets('shows the translated title and the sprint it arrives in', (
    tester,
  ) async {
    await pumpView(
      tester,
      const SprintPlaceholderView(titleKey: 'portfolio.title', sprint: 4),
    );

    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.text('Portfolio'),
      ),
      findsOneWidget,
    );
    expect(find.text('This screen arrives in Sprint 4.'), findsOneWidget);
    expect(find.textContaining('@sprint'), findsNothing);
  });

  testWidgets('fits a small phone at 200% text scale', (tester) async {
    tester.view
      ..physicalSize = const Size(320, 480)
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await pumpView(
      tester,
      const SprintPlaceholderView(titleKey: 'profile.title', sprint: 5),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('This screen arrives in Sprint 5.'), findsOneWidget);
  });

  testWidgets('takes the body colour from the theme', (tester) async {
    const onSurfaceVariant = Color(0xFF445566);
    await pumpView(
      tester,
      const SprintPlaceholderView(titleKey: 'home.title', sprint: 3),
      theme: ThemeData(
        colorScheme: const ColorScheme.light(
          onSurfaceVariant: onSurfaceVariant,
        ),
      ),
    );

    final body = tester.widget<Text>(
      find.text('This screen arrives in Sprint 3.'),
    );

    expect(body.style?.color, onSurfaceVariant);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/routes/app_pages.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/app/theme/app_theme.dart';
import 'package:foresight/app/translations/app_translations.dart';
import 'package:foresight/modules/not_found/not_found_view.dart';
import 'package:get/get.dart';

import '../../helpers/fake_navigation_service.dart';
import '../../helpers/screen_harness.dart';
import '../../helpers/test_initial_binding.dart';

void main() {
  late FakeNavigationService navigation;

  setUp(() => navigation = FakeNavigationService());
  tearDown(Get.reset);

  Future<void> pumpView(WidgetTester tester, {ThemeData? theme}) async {
    await tester.pumpWidget(
      GetMaterialApp(
        theme: theme,
        translations: AppTranslations(),
        locale: AppTranslations.locale,
        fallbackLocale: AppTranslations.fallbackLocale,
        initialBinding: TestInitialBinding(navigation: navigation),
        initialRoute: Routes.notFound,
        getPages: [AppPages.notFound()],
        defaultTransition: Transition.noTransition,
        transitionDuration: Duration.zero,
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('shows the translated title, body and button', (tester) async {
    await pumpView(tester, theme: AppTheme.light);
    await expectAccessibleScreen(tester);

    expect(find.byType(NotFoundView), findsOneWidget);
    expect(find.text('Page not found'), findsOneWidget);
    expect(find.text("We couldn't find that page."), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Go to home'), findsOneWidget);
    expect(navigation.calls, isEmpty);
  });

  testWidgets('the button asks the view model to go home', (tester) async {
    await pumpView(tester);

    await tester.tap(find.text('Go to home'));
    await tester.pump();

    expect(navigation.calls, <NavigationCall>[
      (method: 'backToRoot', route: null, arguments: null),
      (method: 'offAllNamed', route: Routes.home, arguments: null),
    ]);
  });

  testWidgets('announces the title as a heading and the button as a button', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpView(tester);

    expect(
      tester.getSemantics(find.text('Page not found')),
      isSemantics(label: 'Page not found', isHeader: true),
    );
    expect(
      tester.getSemantics(find.byType(FilledButton)),
      isSemantics(
        label: 'Go to home',
        isButton: true,
        hasTapAction: true,
        hasEnabledState: true,
        isEnabled: true,
        isFocusable: true,
      ),
    );
    handle.dispose();
  });

  testWidgets('gives the button a touch target of at least 44pt', (
    tester,
  ) async {
    await pumpView(tester);

    final size = tester.getSize(find.byType(FilledButton));

    expect(size.height, greaterThanOrEqualTo(44));
    expect(size.width, greaterThanOrEqualTo(44));
  });

  testWidgets('fits a small phone at 200% text scale', (tester) async {
    tester.view
      ..physicalSize = const Size(320, 480)
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await pumpView(tester);

    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('Go to home'));
    await tester.tap(find.text('Go to home'));
    expect(navigation.calls.last.route, Routes.home);
  });

  testWidgets('takes its colours from the theme', (tester) async {
    const onSurface = Color(0xFF112233);
    const onSurfaceVariant = Color(0xFF445566);
    await pumpView(
      tester,
      theme: ThemeData(
        colorScheme: const ColorScheme.light(
          onSurface: onSurface,
          onSurfaceVariant: onSurfaceVariant,
        ),
      ),
    );

    Color? colourOf(String text) =>
        tester.widget<Text>(find.text(text)).style?.color;

    expect(colourOf('Page not found'), onSurface);
    expect(colourOf("We couldn't find that page."), onSurfaceVariant);
    expect(tester.widget<Icon>(find.byType(Icon)).color, onSurfaceVariant);
  });
}

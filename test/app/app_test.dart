import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/app.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/app/theme/app_theme.dart';
import 'package:foresight/app/theme/semantic_colors.dart';
import 'package:foresight/app/translations/app_translations.dart';
import 'package:foresight/app/translations/en_us.dart';
import 'package:get/get.dart';

import '../helpers/fake_session_service.dart';
import '../helpers/test_initial_binding.dart';

void main() {
  late FakeSessionService session;

  setUp(() => session = FakeSessionService());

  tearDown(Get.reset);

  Future<void> boot(WidgetTester tester) async {
    await tester.pumpWidget(
      ForesightApp(initialBinding: TestInitialBinding(session: session)),
    );
    await tester.pumpAndSettle();
  }

  Finder appBarTitle(String text) =>
      find.descendant(of: find.byType(AppBar), matching: find.text(text));

  BuildContext screenContext(WidgetTester tester) =>
      tester.element(find.byType(Scaffold));

  testWidgets('signed out, it boots to the Welcome placeholder', (
    tester,
  ) async {
    await boot(tester);

    expect(Get.currentRoute, Routes.welcome);
    expect(appBarTitle('Welcome'), findsOneWidget);
    expect(find.text('This screen arrives in Sprint 2.'), findsOneWidget);
    expect(Get.key.currentState!.canPop(), isFalse);
  });

  testWidgets('fully onboarded, it shows Home', (tester) async {
    session
      ..isAuthenticated = true
      ..hasAcceptedCurrentDisclosures = true;

    await boot(tester);

    expect(Get.currentRoute, Routes.home);
    expect(appBarTitle('Home'), findsOneWidget);
    expect(find.text('This screen arrives in Sprint 3.'), findsOneWidget);
  });

  testWidgets('an unknown route shows the not-found screen', (tester) async {
    await boot(tester);

    unawaited(Get.toNamed<Object?>('/no-such-route'));
    await tester.pumpAndSettle();

    expect(find.text('Page not found'), findsOneWidget);
    expect(find.text('Go to home'), findsOneWidget);
  });

  testWidgets('it uses the light theme, which carries SemanticColors', (
    tester,
  ) async {
    await boot(tester);

    final theme = Theme.of(screenContext(tester));
    expect(theme.brightness, Brightness.light);
    expect(theme.colorScheme, AppTheme.light.colorScheme);
    expect(theme.extension<SemanticColors>(), SemanticColors.light);
    expect(
      SemanticColors.of(screenContext(tester)),
      same(theme.extension<SemanticColors>()),
    );
  });

  testWidgets('it shows translated text, never raw keys', (tester) async {
    await boot(tester);

    expect(Get.locale, AppTranslations.locale);
    expect(tester.widget<Title>(find.byType(Title)).title, enUs['app.name']);
    for (final key in enUs.keys) {
      expect(find.text(key), findsNothing, reason: 'raw key "$key" shown');
    }
    final texts = tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => t.data)
        .whereType<String>();
    expect(texts, isNotEmpty);
    for (final text in texts) {
      expect(text, isNot(contains('@')), reason: 'unfilled parameter');
      expect(
        text,
        isNot(matches(RegExp(r'^[a-z0-9_]+(\.[a-z0-9_]+)+$'))),
        reason: '"$text" looks like a translation key',
      );
    }
  });
}

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/translations/app_translations.dart';
import 'package:foresight/core/security/privacy_cover.dart';
import 'package:get/get.dart';

/// The cover shows the app name; the content is a balance.
final Finder _cover = find.text('Foresight');
final Finder _content = find.text('balance');

void main() {
  tearDown(Get.reset);

  Widget app({bool? enabled, ThemeData? theme}) => GetMaterialApp(
    theme: theme,
    translations: AppTranslations(),
    locale: AppTranslations.locale,
    fallbackLocale: AppTranslations.fallbackLocale,
    home: PrivacyCover(enabled: enabled, child: const Text('balance')),
  );

  Future<void> lifecycle(WidgetTester tester, AppLifecycleState state) async {
    tester.binding.handleAppLifecycleStateChanged(state);
    await tester.pump();
  }

  testWidgets('enabled: covers from inactive until resumed', (tester) async {
    await tester.pumpWidget(app(enabled: true));
    expect(_cover, findsNothing);
    expect(_content, findsOneWidget);

    // Drawn at inactive, before the app-switcher snapshot is taken.
    await lifecycle(tester, AppLifecycleState.inactive);
    expect(_cover, findsOneWidget);

    for (final state in <AppLifecycleState>[
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
    ]) {
      await lifecycle(tester, state);
      expect(_cover, findsOneWidget, reason: '$state');
    }

    await lifecycle(tester, AppLifecycleState.resumed);
    expect(_cover, findsNothing);
    expect(_content, findsOneWidget);
  });

  testWidgets('disabled: never covers', (tester) async {
    await tester.pumpWidget(app(enabled: false));

    await lifecycle(tester, AppLifecycleState.inactive);
    expect(_cover, findsNothing);
    expect(find.byType(Stack), findsNothing);

    await lifecycle(tester, AppLifecycleState.resumed);
    expect(_content, findsOneWidget);
  });

  testWidgets(
    'by default only iOS is covered',
    (tester) async {
      await tester.pumpWidget(app());

      await lifecycle(tester, AppLifecycleState.inactive);

      expect(
        _cover,
        defaultTargetPlatform == TargetPlatform.iOS
            ? findsOneWidget
            : findsNothing,
      );
    },
    variant: const TargetPlatformVariant(<TargetPlatform>{
      TargetPlatform.iOS,
      TargetPlatform.android,
    }),
  );

  testWidgets('turning it off removes the cover and stops listening', (
    tester,
  ) async {
    await tester.pumpWidget(app(enabled: true));
    await lifecycle(tester, AppLifecycleState.inactive);
    expect(_cover, findsOneWidget);

    await tester.pumpWidget(app(enabled: false));
    expect(_cover, findsNothing);

    await lifecycle(tester, AppLifecycleState.resumed);
    await lifecycle(tester, AppLifecycleState.inactive);
    expect(_cover, findsNothing);

    // And on again.
    await tester.pumpWidget(app(enabled: true));
    await lifecycle(tester, AppLifecycleState.resumed);
    await lifecycle(tester, AppLifecycleState.inactive);
    expect(_cover, findsOneWidget);
  });

  testWidgets('the cover is opaque and takes its colours from the theme', (
    tester,
  ) async {
    const surface = Color(0xFF102030);
    const onSurface = Color(0xFFE0D0C0);
    await tester.pumpWidget(
      app(
        enabled: true,
        theme: ThemeData(
          colorScheme: const ColorScheme.dark(
            surface: surface,
            onSurface: onSurface,
          ),
        ),
      ),
    );

    await lifecycle(tester, AppLifecycleState.inactive);

    final material = tester.widget<Material>(
      find.ancestor(of: _cover, matching: find.byType(Material)).first,
    );
    expect(material.color, surface);
    expect(material.color!.a, 1);
    expect(tester.widget<Text>(_cover).style?.color, onSurface);
    expect(
      tester.getSize(find.byType(Positioned).last),
      tester.getSize(find.byType(PrivacyCover)),
    );
  });

  testWidgets('a cover removed after dispose causes no error', (tester) async {
    await tester.pumpWidget(app(enabled: true));
    await tester.pumpWidget(const SizedBox());

    await lifecycle(tester, AppLifecycleState.inactive);
    await lifecycle(tester, AppLifecycleState.resumed);

    expect(tester.takeException(), isNull);
  });
}

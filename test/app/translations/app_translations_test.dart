import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/translations/app_translations.dart';
import 'package:foresight/app/translations/en_us.dart';
import 'package:get/get.dart';

import '../../helpers/translations.dart';

void main() {
  tearDown(Get.reset);

  group('AppTranslations', () {
    test('ships en_US only', () {
      expect(AppTranslations().keys, <String, Map<String, String>>{
        'en_US': enUs,
      });
    });

    test('locale and fallback locale are en_US', () {
      expect(AppTranslations.locale, const Locale('en', 'US'));
      expect(AppTranslations.fallbackLocale, const Locale('en', 'US'));
    });

    test('the locale matches a translation map', () {
      expect(
        AppTranslations().keys,
        contains(AppTranslations.locale.toString()),
      );
      expect(
        AppTranslations().keys,
        contains(AppTranslations.fallbackLocale.toString()),
      );
    });

    test('.tr resolves keys once the test helper has run', () {
      useAppTranslations();

      expect('app.name'.tr, 'Foresight');
      expect(
        'placeholder.coming_in_sprint'.trParams(<String, String>{
          'sprint': '3',
        }),
        'This screen arrives in Sprint 3.',
      );
    });

    testWidgets('.tr resolves keys inside a GetMaterialApp', (tester) async {
      await tester.pumpWidget(
        GetMaterialApp(
          translations: AppTranslations(),
          locale: AppTranslations.locale,
          fallbackLocale: AppTranslations.fallbackLocale,
          home: Builder(builder: (context) => Text('not_found.title'.tr)),
        ),
      );

      expect(find.text('Page not found'), findsOneWidget);
    });
  });
}

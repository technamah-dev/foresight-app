import 'package:flutter/material.dart';
import 'package:foresight/app/routes/app_pages.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/app/theme/app_theme.dart';
import 'package:foresight/app/translations/app_translations.dart';
import 'package:get/get.dart';

class ForesightApp extends StatelessWidget {
  const ForesightApp({required this.initialBinding, super.key});

  /// Tests pass a binding that registers fakes.
  final Bindings initialBinding;

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      onGenerateTitle: (_) => 'app.name'.tr,
      theme: AppTheme.light,
      themeMode: ThemeMode.light,
      translations: AppTranslations(),
      locale: AppTranslations.locale,
      fallbackLocale: AppTranslations.fallbackLocale,
      initialBinding: initialBinding,
      // The guards send signed-out and not-yet-onboarded users onwards.
      initialRoute: Routes.home,
      getPages: AppPages.buildPages(),
      unknownRoute: AppPages.notFound(),
    );
  }
}

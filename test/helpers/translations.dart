import 'package:foresight/app/translations/app_translations.dart';
import 'package:get/get.dart';

/// Makes `'key'.tr` work in tests that do not pump a `GetMaterialApp`.
/// `Get.reset()` clears the translations again (but not the locale).
void useAppTranslations() {
  Get
    ..locale = AppTranslations.locale
    ..fallbackLocale = AppTranslations.fallbackLocale
    ..addTranslations(AppTranslations().keys);
}

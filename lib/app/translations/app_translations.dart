import 'dart:ui';

import 'package:foresight/app/translations/en_us.dart';
import 'package:get/get.dart';

class AppTranslations extends Translations {
  static const locale = Locale('en', 'US');
  static const fallbackLocale = Locale('en', 'US');

  @override
  Map<String, Map<String, String>> get keys => {'en_US': enUs};
}

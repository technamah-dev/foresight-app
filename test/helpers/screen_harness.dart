import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/theme/app_theme.dart';
import 'package:foresight/app/translations/app_translations.dart';
import 'package:get/get.dart';

/// A phone-sized screen.
const Size phoneSize = Size(360, 640);

/// `--dart-define=FORESIGHT_DARK=true` runs every screen test in the dark
/// theme: `tool/check.sh` runs the screen tests once more so, so each
/// screen's contrast, tap target and label checks also hold in dark mode
/// (Sprint 22 spec D3).
const bool darkScreens = bool.fromEnvironment('FORESIGHT_DARK');

/// Pumps [screen] in the app's theme and translations on a phone-sized
/// surface. The screen's view model must already be registered with Get.
/// [textScale] 2 checks the 200% text size: an overflow fails the test.
Future<void> pumpScreen(
  WidgetTester tester,
  Widget screen, {
  double textScale = 1,
}) async {
  await tester.binding.setSurfaceSize(phoneSize);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    GetMaterialApp(
      theme: darkScreens ? AppTheme.dark : AppTheme.light,
      translations: AppTranslations(),
      locale: AppTranslations.locale,
      fallbackLocale: AppTranslations.fallbackLocale,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: screen,
    ),
  );
  await tester.pump();
}

/// Checks the current viewport. Call again after scrolling to lower actions.
Future<void> expectAccessibleScreen(WidgetTester tester) async {
  await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
  await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
  await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  await expectLater(tester, meetsGuideline(textContrastGuideline));
}

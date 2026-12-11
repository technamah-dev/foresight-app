// Goldens for the core design-system widgets. The Inter font is not in the
// repository yet, so text renders in the test font; regenerate with
// `flutter test --update-goldens test/app/widgets` once it is.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/theme/app_theme.dart';
import 'package:foresight/app/translations/app_translations.dart';
import 'package:foresight/app/widgets/practice_disclaimer.dart';
import 'package:foresight/app/widgets/primary_button.dart';
import 'package:foresight/app/widgets/state_views.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:get/get.dart';

void main() {
  tearDown(Get.reset);

  Future<void> golden(
    WidgetTester tester,
    String name,
    Widget child, {
    Size size = const Size(360, 120),
  }) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      GetMaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        translations: AppTranslations(),
        locale: AppTranslations.locale,
        home: Scaffold(
          body: RepaintBoundary(
            key: const ValueKey<String>('golden'),
            child: Padding(padding: const EdgeInsets.all(16), child: child),
          ),
        ),
      ),
    );
    await expectLater(
      find.byKey(const ValueKey<String>('golden')),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('PrimaryButton states', (tester) async {
    await golden(
      tester,
      'primary_button',
      Column(
        children: <Widget>[
          PrimaryButton(label: 'Continue', onPressed: () {}),
          const SizedBox(height: 8),
          const PrimaryButton(label: 'Continue', onPressed: null),
          const SizedBox(height: 8),
          PrimaryButton(label: 'Continue', loading: true, onPressed: () {}),
          const SizedBox(height: 8),
          PrimaryButton(
            label: 'Delete my account',
            destructive: true,
            onPressed: () {},
          ),
        ],
      ),
      size: const Size(360, 300),
    );
  });

  testWidgets('PracticeDisclaimer', (tester) async {
    await golden(tester, 'practice_disclaimer', const PracticeDisclaimer());
  });

  testWidgets('ErrorView', (tester) async {
    await golden(
      tester,
      'error_view',
      ErrorView(
        failure: const NetworkFailure(),
        titleKey: 'launch.error_title',
        onRetry: () {},
        secondaryLabelKey: 'common.sign_out',
        onSecondary: () {},
      ),
      size: const Size(360, 460),
    );
  });
}

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/app/widgets/practice_disclaimer.dart';
import 'package:foresight/modules/welcome/welcome_view.dart';
import 'package:foresight/modules/welcome/welcome_view_model.dart';
import 'package:get/get.dart';

import '../../helpers/fake_navigation_service.dart';
import '../../helpers/recording_analytics_service.dart';
import '../../helpers/screen_harness.dart';

void main() {
  late FakeNavigationService navigation;

  setUp(() {
    navigation = FakeNavigationService();
    Get.put<WelcomeViewModel>(
      WelcomeViewModel(
        navigation: navigation,
        analytics: RecordingAnalyticsService(),
      ),
    );
  });

  tearDown(Get.reset);

  testWidgets('Tab visits both actions in order and Enter activates them', (
    tester,
  ) async {
    await pumpScreen(tester, const WelcomeView());
    for (final label in ['Get started', 'I already have an account']) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(
        tester.getSemantics(find.text(label)),
        isSemantics(label: label, isButton: true, isFocused: true),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
    }
    expect(navigation.calls.map((call) => call.route), [
      Routes.signUp,
      Routes.signUp,
    ]);
  });

  for (final scale in <double>[1, 2]) {
    testWidgets('shows the name, tagline, disclaimer and both buttons at '
        '${scale * 100}% text', (tester) async {
      await pumpScreen(tester, const WelcomeView(), textScale: scale);
      await expectAccessibleScreen(tester);

      expect(find.text('Foresight'), findsOneWidget);
      expect(find.textContaining('practise trading'), findsOneWidget);
      expect(find.byType(PracticeDisclaimer), findsOneWidget);
      for (final label in <String>[
        'Get started',
        'I already have an account',
      ]) {
        await tester.ensureVisible(find.text(label));
        await tester.pump();
        await tester.tap(find.text(label));
      }

      expect(navigation.calls.map((call) => call.route), <String>[
        Routes.signUp,
        Routes.signUp,
      ]);
    });
  }
}

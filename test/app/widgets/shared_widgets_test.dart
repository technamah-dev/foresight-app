import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/theme/semantic_colors.dart';
import 'package:foresight/app/widgets/otp_code_field.dart';
import 'package:foresight/app/widgets/practice_disclaimer.dart';
import 'package:foresight/app/widgets/primary_button.dart';
import 'package:foresight/app/widgets/state_views.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:get/get.dart';

import '../../helpers/screen_harness.dart';

void main() {
  tearDown(Get.reset);

  Widget frame(Widget child) => Scaffold(
    body: Padding(padding: const EdgeInsets.all(16), child: child),
  );

  group('PrimaryButton', () {
    testWidgets('fills the width and calls back', (tester) async {
      var taps = 0;
      await pumpScreen(
        tester,
        frame(PrimaryButton(label: 'Go', onPressed: () => taps++)),
      );

      await tester.tap(find.text('Go'));
      expect(taps, 1);
      expect(tester.getSize(find.byType(FilledButton)).width, 328);
      expect(
        tester.getSize(find.byType(FilledButton)).height,
        greaterThanOrEqualTo(44),
      );
    });

    testWidgets('while loading, ignores taps and keeps its label for '
        'screen readers', (tester) async {
      var taps = 0;
      await pumpScreen(
        tester,
        frame(
          PrimaryButton(label: 'Go', loading: true, onPressed: () => taps++),
        ),
      );

      await tester.tap(find.byType(FilledButton));
      expect(taps, 0);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.bySemanticsLabel('Go'), findsOneWidget);
    });

    testWidgets('a destructive button uses the warning colour', (tester) async {
      await pumpScreen(
        tester,
        frame(
          PrimaryButton(label: 'Delete', destructive: true, onPressed: () {}),
        ),
      );

      final button = tester.widget<FilledButton>(find.byType(FilledButton));
      expect(
        button.style!.backgroundColor!.resolve(<WidgetState>{}),
        SemanticColors.light.warning,
      );
    });

    testWidgets('without a callback it is disabled', (tester) async {
      await pumpScreen(
        tester,
        frame(const PrimaryButton(label: 'Go', onPressed: null)),
      );

      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).enabled,
        isFalse,
      );
    });
  });

  testWidgets('PracticeDisclaimer says points have no cash value', (
    tester,
  ) async {
    await pumpScreen(tester, frame(const PracticeDisclaimer()));

    expect(find.textContaining('no cash value'), findsOneWidget);
  });

  group('state views', () {
    testWidgets('LoadingView announces its label', (tester) async {
      await pumpScreen(
        tester,
        const Scaffold(body: LoadingView(labelKey: 'launch.loading')),
      );

      expect(find.bySemanticsLabel('Getting things ready'), findsOneWidget);
    });

    testWidgets('ErrorView shows the failure, Retry and the second action', (
      tester,
    ) async {
      var retries = 0;
      var seconds = 0;
      await pumpScreen(
        tester,
        Scaffold(
          body: ErrorView(
            failure: const NetworkFailure(),
            titleKey: 'launch.error_title',
            onRetry: () => retries++,
            secondaryLabelKey: 'common.sign_out',
            onSecondary: () => seconds++,
          ),
        ),
        textScale: 2,
      );

      expect(find.text("We couldn't load your account"), findsOneWidget);
      expect(find.textContaining("You're offline"), findsOneWidget);
      for (final label in <String>['Try again', 'Sign out']) {
        await tester.ensureVisible(find.text(label));
        await tester.pump();
        await tester.tap(find.text(label));
      }
      expect((retries, seconds), (1, 1));
    });

    testWidgets('ErrorView without a title or second action', (tester) async {
      await pumpScreen(
        tester,
        Scaffold(
          body: ErrorView(failure: const ServerFailure(), onRetry: () {}),
        ),
      );

      expect(find.byType(TextButton), findsNothing);
      expect(find.textContaining('on our side'), findsOneWidget);
    });
  });

  group('OtpCodeField', () {
    testWidgets('keeps six digits and completes once they are in', (
      tester,
    ) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      final completed = <String>[];
      await pumpScreen(
        tester,
        frame(
          OtpCodeField(
            controller: controller,
            label: 'Code',
            errorText: 'Wrong code',
            onCompleted: completed.add,
          ),
        ),
      );

      await tester.enterText(find.byType(TextField), '12a3');
      expect(controller.text, '123');
      expect(completed, isEmpty);
      await tester.enterText(find.byType(TextField), '12345678');
      expect(controller.text, '123456');
      expect(completed, <String>['123456']);
      expect(find.text('Wrong code'), findsOneWidget);

      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.autofillHints, contains(AutofillHints.oneTimeCode));
      expect(field.enableSuggestions, isFalse);
      expect(field.enableInteractiveSelection, isFalse);
      expect(field.enableIMEPersonalizedLearning, isFalse);
      expect(field.autocorrect, isFalse);
    });
  });
}

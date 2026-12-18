import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/theme/app_theme.dart';
import 'package:foresight/app/theme/semantic_colors.dart';
import 'package:foresight/core/services/dialog_service.dart';
import 'package:get/get.dart';

void main() {
  const service = GetDialogService();

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(
      GetMaterialApp(theme: AppTheme.light, home: const Scaffold()),
    );
  }

  Future<bool> ask(WidgetTester tester, {bool destructive = false}) {
    final answer = service.confirm(
      titleKey: 'title.key',
      messageKey: 'message.key',
      confirmKey: 'confirm.key',
      destructive: destructive,
    );
    return answer;
  }

  tearDown(Get.reset);

  testWidgets('confirm shows the texts and is true on confirm', (tester) async {
    await pumpApp(tester);
    final answer = ask(tester);
    await tester.pumpAndSettle();

    expect(find.text('title.key'), findsOneWidget);
    expect(find.text('message.key'), findsOneWidget);
    expect(find.text('common.cancel'), findsOneWidget);
    await tester.tap(find.text('confirm.key'));
    await tester.pumpAndSettle();

    expect(await answer, isTrue);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('the message fills its placeholders', (tester) async {
    await pumpApp(tester);
    final answer = service.confirm(
      titleKey: 'title.key',
      messageKey: 'Sell for @points?',
      confirmKey: 'confirm.key',
      messageParams: const <String, String>{'points': '21.50 points'},
    );
    await tester.pumpAndSettle();

    expect(find.text('Sell for 21.50 points?'), findsOneWidget);
    await tester.tap(find.text('common.cancel'));
    await tester.pumpAndSettle();
    expect(await answer, isFalse);
  });

  testWidgets('cancel is false', (tester) async {
    await pumpApp(tester);
    final answer = ask(tester);
    await tester.pumpAndSettle();

    await tester.tap(find.text('common.cancel'));
    await tester.pumpAndSettle();

    expect(await answer, isFalse);
  });

  testWidgets('dismissing the dialog is false', (tester) async {
    await pumpApp(tester);
    final answer = ask(tester);
    await tester.pumpAndSettle();

    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();

    expect(await answer, isFalse);
  });

  testWidgets('a destructive confirm uses the warning colour', (tester) async {
    await pumpApp(tester);
    final answer = ask(tester, destructive: true);
    await tester.pumpAndSettle();

    final button = tester.widget<TextButton>(
      find.widgetWithText(TextButton, 'confirm.key'),
    );
    final colour = button.style!.foregroundColor!.resolve(<WidgetState>{});
    expect(colour, SemanticColors.light.warning);
    final cancel = tester.widget<TextButton>(
      find.widgetWithText(TextButton, 'common.cancel'),
    );
    expect(cancel.style, isNull);

    await tester.tap(find.text('confirm.key'));
    await tester.pumpAndSettle();
    expect(await answer, isTrue);
  });

  group('choose', () {
    Future<String?> pick(WidgetTester tester) {
      final answer = service.choose<String>(
        titleKey: 'title.key',
        options: <(String, String)>[('a', 'option.a'), ('b', 'option.b')],
        selected: 'a',
      );
      return answer;
    }

    testWidgets('shows the options as radios and answers the one picked', (
      tester,
    ) async {
      await pumpApp(tester);
      final answer = pick(tester);
      await tester.pumpAndSettle();

      expect(find.text('title.key'), findsOneWidget);
      expect(find.byType(RadioListTile<String>), findsNWidgets(2));
      expect(
        tester
            .widget<RadioGroup<String>>(find.byType(RadioGroup<String>))
            .groupValue,
        'a',
      );
      await tester.tap(find.text('option.b'));
      await tester.pumpAndSettle();

      expect(await answer, 'b');
      expect(find.text('title.key'), findsNothing);
    });

    testWidgets('dismissing answers null', (tester) async {
      await pumpApp(tester);
      final answer = pick(tester);
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();

      expect(await answer, isNull);
    });
  });

  testWidgets('showMessage shows the text for a few seconds', (tester) async {
    await pumpApp(tester);

    service.showMessage('message.key');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('message.key'), findsOneWidget);

    await tester.pump(GetDialogService.messageDuration);
    await tester.pumpAndSettle();
    expect(find.text('message.key'), findsNothing);
  });

  group('prompt', () {
    Future<String?> prompt({String initial = 'Sample'}) => service.prompt(
      titleKey: 'title.key',
      labelKey: 'label.key',
      confirmKey: 'confirm.key',
      initial: initial,
      maxLength: 30,
    );

    testWidgets('starts from the initial text and answers what was typed', (
      tester,
    ) async {
      await pumpApp(tester);
      final answer = prompt();
      await tester.pumpAndSettle();

      expect(find.text('title.key'), findsOneWidget);
      expect(find.text('label.key'), findsOneWidget);
      expect(find.text('Sample'), findsOneWidget);
      expect(find.text('6/30'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Sample Renamed');
      await tester.tap(find.text('confirm.key'));
      await tester.pumpAndSettle();

      expect(await answer, 'Sample Renamed');
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('the keyboard done key confirms too', (tester) async {
      await pumpApp(tester);
      final answer = prompt(initial: '');
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'Typed');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      expect(await answer, 'Typed');
    });

    testWidgets('cancel and dismissing answer null', (tester) async {
      await pumpApp(tester);
      var answer = prompt();
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Not kept');
      await tester.tap(find.text('common.cancel'));
      await tester.pumpAndSettle();
      expect(await answer, isNull);

      answer = prompt();
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(await answer, isNull);
    });
  });

  testWidgets('a message with an action runs it and closes', (tester) async {
    await pumpApp(tester);
    var acted = 0;

    service.showMessageWithAction(
      'message.key',
      actionKey: 'action.key',
      onAction: () => acted++,
    );
    // The snackbar slides in from below; tap once it is on screen.
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('message.key'), findsOneWidget);
    await tester.tap(find.text('action.key'));
    await tester.pumpAndSettle();

    expect(acted, 1);
    expect(find.text('message.key'), findsNothing);
  });
}

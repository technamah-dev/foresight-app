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
}

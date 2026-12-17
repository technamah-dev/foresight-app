import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/repositories/account_repository.dart';
import 'package:foresight/modules/account_deletion/account_deletion_view.dart';
import 'package:foresight/modules/account_deletion/account_deletion_view_model.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/fake_biometric_service.dart';
import '../../helpers/fake_dialog_service.dart';
import '../../helpers/fake_navigation_service.dart';
import '../../helpers/recording_analytics_service.dart';
import '../../helpers/screen_harness.dart';

class _Account extends Mock implements AccountRepository;

void main() {
  late _Account account;
  late AccountDeletionViewModel viewModel;

  setUp(() {
    account = _Account();
    when(() => account.requestDeletionCode())
        .thenAnswer((_) async => const Ok<void>(null));
    when(() => account.deleteAccount('123456'))
        .thenAnswer((_) async => const Ok<void>(null));
    viewModel = Get.put<AccountDeletionViewModel>(
      AccountDeletionViewModel(
        account: account,
        biometrics: FakeBiometricService(),
        navigation: FakeNavigationService(),
        dialog: FakeDialogService(),
        analytics: RecordingAnalyticsService(),
      ),
    );
  });

  tearDown(Get.reset);

  FilledButton deleteButton(WidgetTester tester) =>
      tester.widget<FilledButton>(find.byType(FilledButton));

  testWidgets('the button waits for the tick, then deletes, at 200% text', (
    tester,
  ) async {
    await pumpScreen(tester, const AccountDeletionView(), textScale: 2);

    expect(find.text('Delete your account'), findsOneWidget);
    expect(deleteButton(tester).enabled, isFalse);
    await tester.ensureVisible(find.byType(Checkbox));
    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    expect(deleteButton(tester).enabled, isTrue);

    await tester.ensureVisible(find.text('Send deletion code'));
    await tester.tap(find.text('Send deletion code'));
    await tester.pumpAndSettle();
    expect(deleteButton(tester).enabled, isFalse);
    await tester.enterText(find.byType(TextField), '123456');
    await tester.pump();
    await tester.ensureVisible(find.text('Delete my account'));
    // The label fades from the disabled colour to white once the button is
    // enabled; check contrast after the fade, not halfway through it.
    await tester.pump(kThemeChangeDuration);
    await expectAccessibleScreen(tester);
    await tester.tap(find.text('Delete my account'));
    await tester.pump();
    verify(() => account.deleteAccount('123456')).called(1);
  });

  testWidgets('a resend clears the prior code and requires new input', (
    tester,
  ) async {
    await pumpScreen(tester, const AccountDeletionView());
    viewModel.understood.value = true;
    await viewModel.sendCode();
    await tester.pump();
    await tester.enterText(find.byType(TextField), '123456');
    await tester.pump();
    expect(deleteButton(tester).enabled, isTrue);
    await tester.ensureVisible(find.text('Resend code'));
    await tester.tap(find.text('Resend code'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).controller.text,
      isEmpty,
    );
    expect(deleteButton(tester).enabled, isFalse);
    verify(() => account.requestDeletionCode()).called(2);
  });

  testWidgets('failed delivery cannot proceed to deletion', (tester) async {
    when(() => account.requestDeletionCode())
        .thenAnswer((_) async => const Err<void>(NetworkFailure()));
    await pumpScreen(tester, const AccountDeletionView());
    viewModel.understood.value = true;
    await viewModel.sendCode();
    await tester.pump();
    expect(find.byType(TextField), findsNothing);
    expect(viewModel.canDelete, isFalse);
    expect(find.textContaining("You're offline"), findsOneWidget);
  });

  testWidgets('while deleting, the tick is locked and the button busy', (
    tester,
  ) async {
    await pumpScreen(tester, const AccountDeletionView());

    viewModel
      ..understood.value = true
      ..state.value = const ViewLoading<void>();
    await tester.pump();

    expect(tester.widget<Checkbox>(find.byType(Checkbox)).onChanged, isNull);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('a failure shows its message', (tester) async {
    await pumpScreen(tester, const AccountDeletionView());

    viewModel.state.value = const ViewFailure<void>(NetworkFailure());
    await tester.pump();

    expect(find.textContaining("You're offline"), findsOneWidget);
  });
}

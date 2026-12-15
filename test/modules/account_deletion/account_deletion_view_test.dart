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
    when(() => account.deleteAccount())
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

    await tester.ensureVisible(find.text('Delete my account'));
    await tester.pump();
    await expectAccessibleScreen(tester);
    await tester.tap(find.text('Delete my account'));
    await tester.pump();
    verify(() => account.deleteAccount()).called(1);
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

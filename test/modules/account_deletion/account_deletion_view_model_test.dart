import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/security/biometric_service.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/repositories/account_repository.dart';
import 'package:foresight/modules/account_deletion/account_deletion_view_model.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/fake_biometric_service.dart';
import '../../helpers/fake_dialog_service.dart';
import '../../helpers/fake_navigation_service.dart';
import '../../helpers/recording_analytics_service.dart';

class _Account extends Mock implements AccountRepository;

void main() {
  late _Account account;
  late FakeBiometricService biometrics;
  late FakeNavigationService navigation;
  late FakeDialogService dialog;
  late RecordingAnalyticsService analytics;
  late AccountDeletionViewModel viewModel;

  setUp(() {
    account = _Account();
    biometrics = FakeBiometricService();
    navigation = FakeNavigationService();
    dialog = FakeDialogService();
    analytics = RecordingAnalyticsService();
    viewModel =
        AccountDeletionViewModel(
            account: account,
            biometrics: biometrics,
            navigation: navigation,
            dialog: dialog,
            analytics: analytics,
          )
          ..codeSent.value = true
          ..code.value = '123456';
    when(() => account.deleteAccount('123456'))
        .thenAnswer((_) async => const Ok<void>(null));
  });

  test('starts idle, and cannot delete until the user ticks', () async {
    expect(viewModel.state.value, isA<ViewIdle<void>>());
    expect(viewModel.canDelete, isFalse);

    await viewModel.delete();

    expect(dialog.confirms, isEmpty);
    verifyNever(() => account.deleteAccount('123456'));
  });

  test('ticked, confirmed and verified: deletes, then Welcome', () async {
    viewModel.understood.value = true;
    expect(viewModel.canDelete, isTrue);

    await viewModel.delete();

    final confirm = dialog.confirms.single;
    expect(confirm.titleKey, 'account_deletion.confirm_title');
    expect(confirm.messageKey, 'account_deletion.confirm_message');
    expect(confirm.confirmKey, 'account_deletion.confirm');
    expect(confirm.destructive, isTrue);
    expect(biometrics.reasons, <BiometricReason>[
      BiometricReason.sensitiveAction,
    ]);
    verify(() => account.deleteAccount('123456')).called(1);
    expect(analytics.names, <String>['account_deleted']);
    expect(navigation.calls.single.method, 'offAllNamed');
    expect(navigation.calls.single.route, Routes.welcome);
    expect(dialog.messages, <String>['account_deletion.done']);
  });

  test('a closed screen cannot finish a pending deletion', () async {
    viewModel.understood.value = true;
    final first = viewModel.delete();
    final second = viewModel.delete();
    viewModel.onDelete();
    await second;
    await first;
    expect(dialog.confirms, hasLength(1));
    verifyNever(() => account.deleteAccount('123456'));
  });

  test('a declined confirmation does nothing', () async {
    viewModel.understood.value = true;
    dialog.confirmAnswer = false;

    await viewModel.delete();

    expect(biometrics.reasons, isEmpty);
    verifyNever(() => account.deleteAccount('123456'));
  });

  test('a device without a passcode relies on the confirmation', () async {
    viewModel.understood.value = true;
    biometrics.fallbackResult = BiometricResult.unavailable;

    await viewModel.delete();

    verify(() => account.deleteAccount('123456')).called(1);
  });

  for (final (result, message) in <(BiometricResult, String?)>[
    (BiometricResult.cancelled, null),
    (BiometricResult.lockedOut, 'app_lock.locked_out'),
    (BiometricResult.failed, 'app_lock.failed'),
  ]) {
    test('a $result check deletes nothing', () async {
      viewModel.understood.value = true;
      biometrics.fallbackResult = result;

      await viewModel.delete();

      verifyNever(() => account.deleteAccount('123456'));
      expect(dialog.messages, <String>[?message]);
      expect(navigation.calls, isEmpty);
    });
  }

  test('a failed deletion shows its failure and stays', () async {
    viewModel.understood.value = true;
    when(() => account.deleteAccount('123456'))
        .thenAnswer((_) async => const Err<void>(ServerFailure()));

    await viewModel.delete();

    final state = viewModel.state.value;
    expect(state, isA<ViewFailure<void>>());
    expect((state as ViewFailure<void>).failure, isA<ServerFailure>());
    expect(navigation.calls, isEmpty);
    expect(analytics.events, isEmpty);
    expect(viewModel.canDelete, isTrue, reason: 'it can be tried again');
  });

  test('cannot start a second deletion while one runs', () async {
    viewModel.understood.value = true;
    final answer = Completer<Result<void>>();
    when(() => account.deleteAccount('123456'))
        .thenAnswer((_) => answer.future);

    final first = viewModel.delete();
    await pumpEventQueue();
    expect(viewModel.deleting, isTrue);
    expect(viewModel.canDelete, isFalse);
    await viewModel.delete();
    answer.complete(const Ok<void>(null));
    await first;

    verify(() => account.deleteAccount('123456')).called(1);
    expect(dialog.confirms, hasLength(1));
  });
}

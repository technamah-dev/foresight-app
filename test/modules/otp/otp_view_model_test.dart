import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/otp_challenge.dart';
import 'package:foresight/data/repositories/auth_repository.dart';
import 'package:foresight/modules/otp/otp_view_model.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/fake_dialog_service.dart';
import '../../helpers/fake_navigation_service.dart';
import '../../helpers/recording_analytics_service.dart';

class _Auth extends Mock implements AuthRepository;

void main() {
  const phone = OtpDestination.phone('+919876543210');
  const challenge = OtpChallenge(
    destination: phone,
    resendAfter: Duration(seconds: 3),
  );
  late _Auth auth;
  late FakeNavigationService navigation;
  late FakeDialogService dialog;
  late RecordingAnalyticsService analytics;

  setUpAll(() => registerFallbackValue(phone));

  setUp(() {
    auth = _Auth();
    navigation = FakeNavigationService();
    dialog = FakeDialogService();
    analytics = RecordingAnalyticsService();
  });

  OtpViewModel build([OtpChallenge? with_ = challenge]) => OtpViewModel(
    challenge: with_,
    auth: auth,
    navigation: navigation,
    dialog: dialog,
    analytics: analytics,
  )..onInit();

  group('without a challenge (a deep link)', () {
    test('only offers to start again', () async {
      final viewModel = build(null);

      expect(viewModel.hasChallenge, isFalse);
      expect(viewModel.maskedDestination, isEmpty);
      expect(viewModel.resendSeconds.value, 0);
      await viewModel.verify('123456');
      await viewModel.resend();
      verifyNever(() => auth.verifyOtp(any(), any()));
      verifyNever(() => auth.requestOtp(any()));

      viewModel.startAgain();
      expect(navigation.calls.single.method, 'offAllNamed');
      expect(navigation.calls.single.route, Routes.welcome);
    });
  });

  test('shows where the code went, masked', () {
    expect(build().maskedDestination, '•••• 3210');
  });

  test('a right code signs in and goes through Launch', () async {
    final answer = Completer<Result<bool>>();
    when(() => auth.verifyOtp(phone, '123456'))
        .thenAnswer((_) => answer.future);
    final viewModel = build();

    final verifying = viewModel.verify('123456');
    expect(viewModel.verifying, isTrue);
    await viewModel.verify('123456');
    answer.complete(const Ok<bool>(true));
    await verifying;

    verify(() => auth.verifyOtp(phone, '123456')).called(1);
    expect(navigation.calls.single.method, 'offAllNamed');
    expect(navigation.calls.single.route, Routes.launch);
    expect(analytics.events.single.parameters, <String, Object>{
      'new_user': true,
    });
  });

  test('a wrong code is an inline error and clears the field', () async {
    when(() => auth.verifyOtp(phone, '000000'))
        .thenAnswer((_) async => const Err<bool>(ValidationFailure()));
    final viewModel = build();
    viewModel.codeController.text = '000000';

    await viewModel.verify('000000');

    expect(viewModel.errorKey.value, 'otp.error_wrong_code');
    expect(viewModel.codeController.text, isEmpty);
    expect(viewModel.state.value, isA<ViewIdle<void>>());
    expect(navigation.calls, isEmpty);
  });

  test('other failures show their own message', () async {
    when(() => auth.verifyOtp(phone, '123456'))
        .thenAnswer((_) async => const Err<bool>(RateLimitedFailure()));
    final viewModel = build();

    await viewModel.verify('123456');

    expect(viewModel.errorKey.value, 'failure.rate_limited');
  });

  test('the resend countdown runs from the server delay to zero', () {
    fakeAsync((async) {
      final viewModel = build();
      expect(viewModel.resendSeconds.value, 3);

      async.elapse(const Duration(seconds: 1));
      expect(viewModel.resendSeconds.value, 2);
      async.elapse(const Duration(seconds: 5));
      expect(viewModel.resendSeconds.value, 0);
      expect(async.periodicTimerCount, 0);
    });
  });

  test('resend waits for the countdown, then sends a new code', () {
    fakeAsync((async) {
      const next = OtpChallenge(
        destination: phone,
        resendAfter: Duration(seconds: 60),
      );
      when(() => auth.requestOtp(phone))
          .thenAnswer((_) async => const Ok<OtpChallenge>(next));
      final viewModel = build()..errorKey.value = 'otp.error_wrong_code';

      unawaited(viewModel.resend());
      async.flushMicrotasks();
      verifyNever(() => auth.requestOtp(any()));

      async.elapse(const Duration(seconds: 3));
      unawaited(viewModel.resend());
      async.flushMicrotasks();

      verify(() => auth.requestOtp(phone)).called(1);
      expect(viewModel.resendSeconds.value, 60);
      expect(viewModel.errorKey.value, isNull);
      expect(viewModel.resending.value, isFalse);
      expect(dialog.messages, <String>['otp.code_sent']);
      viewModel.onClose();
      expect(async.periodicTimerCount, 0);
    });
  });

  test('a failed resend shows the failure and allows another try', () {
    fakeAsync((async) {
      when(() => auth.requestOtp(phone))
          .thenAnswer((_) async => const Err<OtpChallenge>(NetworkFailure()));
      final viewModel = build(
        const OtpChallenge(destination: phone, resendAfter: Duration.zero),
      );

      unawaited(viewModel.resend());
      async.flushMicrotasks();

      expect(viewModel.errorKey.value, 'failure.network');
      expect(viewModel.resending.value, isFalse);
      expect(dialog.messages, isEmpty);
    });
  });

  test('a second resend while one is running is ignored', () {
    fakeAsync((async) {
      final answer = Completer<Result<OtpChallenge>>();
      when(() => auth.requestOtp(phone)).thenAnswer((_) => answer.future);
      final viewModel = build(
        const OtpChallenge(destination: phone, resendAfter: Duration.zero),
      );

      unawaited(viewModel.resend());
      unawaited(viewModel.resend());
      async.flushMicrotasks();

      verify(() => auth.requestOtp(phone)).called(1);
    });
  });

  test('closing stops the countdown', () {
    fakeAsync((async) {
      build().onClose();

      expect(async.periodicTimerCount, 0);
    });
  });
}

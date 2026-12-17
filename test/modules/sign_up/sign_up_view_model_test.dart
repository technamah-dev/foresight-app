import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/services/privacy_policy_service.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/otp_challenge.dart';
import 'package:foresight/data/repositories/auth_repository.dart';
import 'package:foresight/modules/sign_up/sign_up_view_model.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/fake_dialog_service.dart';
import '../../helpers/fake_navigation_service.dart';
import '../../helpers/recording_analytics_service.dart';

class _Auth extends Mock implements AuthRepository;

void main() {
  const phone = OtpDestination.phone('+919876543210');
  const challenge = OtpChallenge(
    destination: phone,
    resendAfter: Duration(seconds: 30),
  );
  late _Auth auth;
  late FakeNavigationService navigation;
  late RecordingAnalyticsService analytics;
  late SignUpViewModel viewModel;

  setUpAll(() => registerFallbackValue(phone));

  setUp(() {
    auth = _Auth();
    navigation = FakeNavigationService();
    analytics = RecordingAnalyticsService();
    viewModel = SignUpViewModel(
      auth: auth,
      navigation: navigation,
      privacyPolicy: PrivacyPolicyService(dialog: FakeDialogService()),
      analytics: analytics,
    );
  });

  test('starts idle on phone, with +91', () {
    expect(viewModel.channel.value, OtpChannel.phone);
    expect(viewModel.countryCode, SignUpViewModel.defaultCountryCode);
    expect(viewModel.countryCode, '+91');
    expect(viewModel.state.value, isA<ViewIdle<void>>());
    expect(viewModel.inputErrorKey.value, isNull);
  });

  test(
    'an invalid phone number shows an inline error and sends nothing',
    () async {
      viewModel.phoneNumberChanged('12');

      await viewModel.sendCode();

      expect(viewModel.inputErrorKey.value, 'sign_up.error_invalid_phone');
      verifyNever(() => auth.requestOtp(any()));
    },
  );

  test('a valid number sends a code and opens OTP with it', () async {
    final answer = Completer<Result<OtpChallenge>>();
    when(() => auth.requestOtp(phone)).thenAnswer((_) => answer.future);
    viewModel.phoneNumberChanged('98765 43210');

    final sending = viewModel.sendCode();
    expect(viewModel.state.value, isA<ViewLoading<void>>());
    expect(viewModel.sending, isTrue);
    await viewModel.sendCode();
    answer.complete(const Ok<OtpChallenge>(challenge));
    await sending;

    verify(() => auth.requestOtp(phone)).called(1);
    expect(viewModel.state.value, isA<ViewIdle<void>>());
    expect(navigation.calls.single.method, 'toNamed');
    expect(navigation.calls.single.route, Routes.otp);
    expect(navigation.calls.single.arguments, same(challenge));
    expect(analytics.events.single.parameters, <String, Object>{
      'channel': 'phone',
    });
  });

  test('another country code is used as typed', () async {
    const us = OtpDestination.phone('+14155550123');
    when(() => auth.requestOtp(us)).thenAnswer(
      (_) async => const Ok<OtpChallenge>(
        OtpChallenge(destination: us, resendAfter: Duration.zero),
      ),
    );
    viewModel
      ..countryCodeChanged('+1')
      ..phoneNumberChanged('(415) 555-0123');

    await viewModel.sendCode();

    verify(() => auth.requestOtp(us)).called(1);
  });

  test('email: invalid is an inline error; valid is sent trimmed', () async {
    const email = OtpDestination.email('trader@example.com');
    when(() => auth.requestOtp(email)).thenAnswer(
      (_) async => const Ok<OtpChallenge>(
        OtpChallenge(destination: email, resendAfter: Duration(seconds: 30)),
      ),
    );
    viewModel
      ..selectChannel(OtpChannel.email)
      ..emailChanged('trader@');
    await viewModel.sendCode();
    expect(viewModel.inputErrorKey.value, 'sign_up.error_invalid_email');

    viewModel.emailChanged('  trader@example.com ');
    expect(viewModel.inputErrorKey.value, isNull);
    await viewModel.sendCode();

    verify(() => auth.requestOtp(email)).called(1);
    expect(analytics.events.single.parameters['channel'], 'email');
  });

  test('a number the server rejects is an inline error', () async {
    when(() => auth.requestOtp(phone))
        .thenAnswer((_) async => const Err<OtpChallenge>(ValidationFailure()));
    viewModel.phoneNumberChanged('9876543210');

    await viewModel.sendCode();

    expect(viewModel.inputErrorKey.value, 'sign_up.error_invalid_phone');
    expect(viewModel.state.value, isA<ViewIdle<void>>());
    expect(navigation.calls, isEmpty);
  });

  test('other failures show below the form until the input changes', () async {
    when(() => auth.requestOtp(phone))
        .thenAnswer((_) async => const Err<OtpChallenge>(RateLimitedFailure()));
    viewModel.phoneNumberChanged('9876543210');

    await viewModel.sendCode();

    final state = viewModel.state.value;
    expect(state, isA<ViewFailure<void>>());
    expect((state as ViewFailure<void>).failure, isA<RateLimitedFailure>());
    expect(analytics.events, isEmpty);

    viewModel.phoneNumberChanged('9876543211');
    expect(viewModel.state.value, isA<ViewIdle<void>>());
  });

  test('switching channel clears the errors', () async {
    viewModel.phoneNumberChanged('1');
    await viewModel.sendCode();

    viewModel.selectChannel(OtpChannel.email);

    expect(viewModel.channel.value, OtpChannel.email);
    expect(viewModel.inputErrorKey.value, isNull);
  });
}

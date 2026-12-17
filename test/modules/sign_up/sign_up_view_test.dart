import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/services/privacy_policy_service.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/otp_challenge.dart';
import 'package:foresight/data/repositories/auth_repository.dart';
import 'package:foresight/modules/sign_up/sign_up_view.dart';
import 'package:foresight/modules/sign_up/sign_up_view_model.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/fake_dialog_service.dart';
import '../../helpers/fake_navigation_service.dart';
import '../../helpers/recording_analytics_service.dart';
import '../../helpers/screen_harness.dart';

class _Auth extends Mock implements AuthRepository;

void main() {
  late _Auth auth;
  late FakeDialogService dialog;
  late SignUpViewModel viewModel;

  setUpAll(() => registerFallbackValue(const OtpDestination.phone('+10')));

  setUp(() {
    auth = _Auth();
    dialog = FakeDialogService();
    viewModel = Get.put<SignUpViewModel>(
      SignUpViewModel(
        auth: auth,
        navigation: FakeNavigationService(),
        privacyPolicy: PrivacyPolicyService(dialog: dialog, url: ''),
        analytics: RecordingAnalyticsService(),
      ),
    );
  });

  tearDown(Get.reset);

  Future<void> send(WidgetTester tester) async {
    await tester.ensureVisible(find.text('Send code'));
    await tester.tap(find.text('Send code'));
    await tester.pump();
  }

  testWidgets('phone: country code and number; a bad number is an inline '
      'error', (tester) async {
    await pumpScreen(tester, const SignUpView());
    await expectAccessibleScreen(tester);

    expect(find.text('Sign in or create an account'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, '+91'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey<String>('phone_number')),
      '12',
    );
    await send(tester);

    expect(find.text('Enter a valid phone number.'), findsOneWidget);
    verifyNever(() => auth.requestOtp(any()));
  });

  testWidgets('at 100% text the phone fields share a row, with icons', (
    tester,
  ) async {
    await pumpScreen(tester, const SignUpView());
    final code = find.byKey(const ValueKey<String>('country_code'));
    final number = find.byKey(const ValueKey<String>('phone_number'));

    expect(tester.getTopLeft(code).dy, tester.getTopLeft(number).dy);
    expect(tester.getTopLeft(code).dx, lessThan(tester.getTopLeft(number).dx));
    expect(find.byIcon(Icons.phone_outlined), findsOneWidget);
    expect(find.byIcon(Icons.mail_outline), findsOneWidget);
  });

  testWidgets('at 200% text the phone fields stack and the toggle has no '
      'icons, so no label is cut off', (tester) async {
    await pumpScreen(tester, const SignUpView(), textScale: 2);
    final code = find.byKey(const ValueKey<String>('country_code'));
    final number = find.byKey(const ValueKey<String>('phone_number'));

    expect(
      tester.getBottomLeft(code).dy,
      lessThan(tester.getTopLeft(number).dy),
    );
    expect(tester.getTopLeft(code).dx, tester.getTopLeft(number).dx);
    expect(tester.getSize(code).width, tester.getSize(number).width);
    expect(find.byIcon(Icons.phone_outlined), findsNothing);
    expect(find.byIcon(Icons.mail_outline), findsNothing);
    expect(find.text('Phone'), findsOneWidget);
    expect(find.text('Email'), findsOneWidget);
  });

  testWidgets('the privacy policy is reachable before sign-in at 200% text', (
    tester,
  ) async {
    await pumpScreen(tester, const SignUpView(), textScale: 2);
    final policy = find.text('Privacy policy');
    await tester.ensureVisible(policy);
    await tester.pumpAndSettle();
    await expectAccessibleScreen(tester);
    await tester.tap(policy);
    expect(dialog.messages, ['privacy.unavailable']);
    verifyNever(() => auth.requestOtp(any()));
  });

  testWidgets('the fields turn off suggestions and autocorrect', (
    tester,
  ) async {
    await pumpScreen(tester, const SignUpView());

    for (final field in tester.widgetList<TextField>(find.byType(TextField))) {
      expect(field.enableSuggestions, isFalse);
      expect(field.autocorrect, isFalse);
    }
  });

  testWidgets('a valid number is sent', (tester) async {
    when(() => auth.requestOtp(any())).thenAnswer(
      (_) async => const Ok<OtpChallenge>(
        OtpChallenge(
          destination: OtpDestination.phone('+919876543210'),
          resendAfter: Duration(seconds: 30),
        ),
      ),
    );
    await pumpScreen(tester, const SignUpView());

    await tester.enterText(
      find.byKey(const ValueKey<String>('phone_number')),
      '9876543210',
    );
    await send(tester);

    verify(() => auth.requestOtp(const OtpDestination.phone('+919876543210')))
        .called(1);
  });

  testWidgets('email: the toggle shows the email field', (tester) async {
    await pumpScreen(tester, const SignUpView());

    await tester.tap(find.text('Email'));
    await tester.pump();
    await tester.enterText(find.byKey(const ValueKey<String>('email')), 'nope');
    await send(tester);

    expect(find.byKey(const ValueKey<String>('phone_number')), findsNothing);
    expect(find.text('Enter a valid email address.'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 300));
    await expectAccessibleScreen(tester);
  });

  testWidgets('a failure shows below the form; sending shows progress, at '
      '200% text', (tester) async {
    await pumpScreen(tester, const SignUpView(), textScale: 2);

    viewModel.state.value = const ViewFailure<void>(RateLimitedFailure());
    await tester.pump();
    expect(find.textContaining('Too many attempts'), findsOneWidget);

    viewModel.state.value = const ViewLoading<void>();
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });
}

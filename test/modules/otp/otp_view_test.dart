import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/otp_challenge.dart';
import 'package:foresight/data/repositories/auth_repository.dart';
import 'package:foresight/modules/otp/otp_view.dart';
import 'package:foresight/modules/otp/otp_view_model.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/fake_dialog_service.dart';
import '../../helpers/fake_navigation_service.dart';
import '../../helpers/recording_analytics_service.dart';
import '../../helpers/screen_harness.dart';

class _Auth extends Mock implements AuthRepository;

void main() {
  const phone = OtpDestination.phone('+919876543210');
  late _Auth auth;
  late FakeNavigationService navigation;

  setUpAll(() => registerFallbackValue(phone));

  setUp(() {
    auth = _Auth();
    navigation = FakeNavigationService();
  });

  tearDown(Get.reset);

  OtpViewModel register(OtpChallenge? challenge) => Get.put<OtpViewModel>(
    OtpViewModel(
      challenge: challenge,
      auth: auth,
      navigation: navigation,
      dialog: FakeDialogService(),
      analytics: RecordingAnalyticsService(),
    ),
  );

  // Unmounts the screen before the view model disposes its controller and
  // stops its countdown.
  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await Get.delete<OtpViewModel>();
  }

  testWidgets('without a challenge only offers to start again', (tester) async {
    register(null);
    await pumpScreen(tester, const OtpView());

    expect(find.byType(TextField), findsNothing);
    expect(
      find.textContaining("There's no sign-in in progress"),
      findsOneWidget,
    );
    await tester.tap(find.text('Start again'));
    expect(navigation.calls.single.route, Routes.welcome);
    await close(tester);
  });

  testWidgets('shows the masked destination and counts down to resend', (
    tester,
  ) async {
    register(
      const OtpChallenge(
        destination: phone,
        resendAfter: Duration(seconds: 30),
      ),
    );
    await pumpScreen(tester, const OtpView());

    expect(find.text('We sent a 6-digit code to •••• 3210.'), findsOneWidget);
    expect(find.text('You can resend the code in 30 s'), findsOneWidget);
    await expectAccessibleScreen(tester);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('You can resend the code in 29 s'), findsOneWidget);
    expect(find.text('Resend code'), findsNothing);
    await close(tester);
  });

  testWidgets('six digits verify; errors show under the field', (tester) async {
    when(() => auth.verifyOtp(phone, '123456'))
        .thenAnswer((_) async => const Ok<bool>(false));
    final viewModel = register(
      const OtpChallenge(destination: phone, resendAfter: Duration.zero),
    );
    await pumpScreen(tester, const OtpView(), textScale: 2);

    await tester.enterText(find.byType(TextField), '123456');
    await tester.pump();
    verify(() => auth.verifyOtp(phone, '123456')).called(1);
    expect(navigation.calls.single.route, Routes.launch);

    viewModel
      ..errorKey.value = 'otp.error_wrong_code'
      ..state.value = const ViewIdle<void>();
    await tester.pump();
    expect(find.textContaining('That code is wrong'), findsOneWidget);
    await expectAccessibleScreen(tester);

    viewModel.state.value = const ViewLoading<void>();
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);
    await close(tester);
  });

  testWidgets('after the countdown, Resend code asks for a new one', (
    tester,
  ) async {
    when(() => auth.requestOtp(phone)).thenAnswer(
      (_) async => const Ok<OtpChallenge>(
        OtpChallenge(destination: phone, resendAfter: Duration.zero),
      ),
    );
    register(
      const OtpChallenge(destination: phone, resendAfter: Duration.zero),
    );
    await pumpScreen(tester, const OtpView());

    await tester.tap(find.text('Resend code'));
    await tester.pump();

    verify(() => auth.requestOtp(phone)).called(1);
    await close(tester);
  });
}

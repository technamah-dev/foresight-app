import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/models/eligibility.dart';
import 'package:foresight/data/repositories/account_repository.dart';
import 'package:foresight/data/repositories/eligibility_repository.dart';
import 'package:foresight/domain/onboarding_flow.dart';
import 'package:foresight/modules/launch/launch_view.dart';
import 'package:foresight/modules/launch/launch_view_model.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/fake_market_repository.dart';
import '../../helpers/fake_navigation_service.dart';
import '../../helpers/fake_session_manager.dart';
import '../../helpers/screen_harness.dart';

class _Eligibility extends Mock implements EligibilityRepository;

class _Account extends Mock implements AccountRepository;

void main() {
  late _Eligibility eligibility;
  late FakeSessionManager session;
  late FakeNavigationService navigation;

  setUp(() {
    eligibility = _Eligibility();
    session = FakeSessionManager(isAuthenticated: true);
    navigation = FakeNavigationService();
  });

  // After the stubs: onReady asks the server on the first frame.
  void register() => Get.put<LaunchViewModel>(
    LaunchViewModel(
      config: FakeConfigRepository(),
      session: session,
      flow: OnboardingFlow(
        eligibility: eligibility,
        account: _Account(),
        session: session,
      ),
      navigation: navigation,
    ),
  );

  tearDown(() async {
    Get.reset();
    await session.close();
  });

  testWidgets('shows progress while loading', (tester) async {
    when(() => eligibility.check())
        .thenAnswer((_) => Completer<Result<Eligibility>>().future);
    register();

    await pumpScreen(tester, const LaunchView());

    expect(find.bySemanticsLabel('Getting things ready'), findsOneWidget);
  });

  testWidgets('a failure offers Retry and Sign out, at 200% text', (
    tester,
  ) async {
    when(() => eligibility.check())
        .thenAnswer((_) async => const Err<Eligibility>(NetworkFailure()));
    register();

    await pumpScreen(tester, const LaunchView(), textScale: 2);
    await tester.pump();
    await expectAccessibleScreen(tester);

    expect(find.text("We couldn't load your account"), findsOneWidget);
    await tester.ensureVisible(find.text('Try again'));
    await tester.tap(find.text('Try again'));
    await tester.pump();
    verify(() => eligibility.check()).called(2);

    await tester.ensureVisible(find.text('Sign out'));
    await tester.tap(find.text('Sign out'));
    await tester.pump();
    expect(session.signOuts, <bool>[false]);
    expect(navigation.calls.last.route, Routes.welcome);
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/account.dart';
import 'package:foresight/data/models/eligibility.dart';
import 'package:foresight/data/repositories/account_repository.dart';
import 'package:foresight/data/repositories/eligibility_repository.dart';
import 'package:foresight/domain/onboarding_flow.dart';
import 'package:foresight/modules/launch/launch_view_model.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/fake_market_repository.dart';
import '../../helpers/fake_navigation_service.dart';
import '../../helpers/fake_session_manager.dart';

class _Eligibility extends Mock implements EligibilityRepository;

class _Account extends Mock implements AccountRepository;

void main() {
  late _Eligibility eligibility;
  late _Account account;
  late FakeSessionManager session;
  late FakeNavigationService navigation;
  late LaunchViewModel viewModel;

  void server({
    bool practice = true,
    bool realMoney = false,
    bool accepted = false,
  }) {
    when(() => eligibility.check()).thenAnswer(
      (_) async => Ok<Eligibility>(
        Eligibility(practiceAllowed: practice, realMoneyAllowed: realMoney),
      ),
    );
    when(() => account.me()).thenAnswer(
      (_) async => Ok<Account>(
        Account(
          id: 'usr_test',
          region: 'IN',
          isPro: false,
          disclosures: Disclosures(
            currentVersion: 'v1',
            acceptedVersion: accepted ? 'v1' : null,
          ),
        ),
      ),
    );
  }

  setUp(() {
    eligibility = _Eligibility();
    account = _Account();
    session = FakeSessionManager(isAuthenticated: true);
    navigation = FakeNavigationService();
    viewModel = LaunchViewModel(
      config: FakeConfigRepository(),
      session: session,
      flow: OnboardingFlow(
        eligibility: eligibility,
        account: account,
        session: session,
      ),
      navigation: navigation,
    );
  });

  tearDown(() => session.close());

  test('starts loading', () {
    expect(viewModel.state.value, isA<ViewLoading<void>>());
  });

  test('maps every onboarding step to its route', () {
    expect(
      LaunchViewModel.routeFor(OnboardingStep.regionCheck),
      Routes.regionCheck,
    );
    expect(LaunchViewModel.routeFor(OnboardingStep.ageRisk), Routes.ageRisk);
    expect(LaunchViewModel.routeFor(OnboardingStep.done), Routes.home);
  });

  test('signed out goes to Welcome without asking for eligibility', () async {
    session.isAuthenticated = false;

    await viewModel.start();

    expect(navigation.calls.single.method, 'offAllNamed');
    expect(navigation.calls.single.route, Routes.welcome);
    verifyNever(() => eligibility.check());
  });

  for (final (name, practice, realMoney, accepted, route)
      in <(String, bool, bool, bool, String)>[
        ('blocked', false, false, false, Routes.regionCheck),
        ('practice only, not accepted', true, false, false, Routes.regionCheck),
        ('real money, not accepted', true, true, false, Routes.ageRisk),
        ('accepted', true, false, true, Routes.home),
      ]) {
    test('$name replaces the stack with $route', () async {
      server(practice: practice, realMoney: realMoney, accepted: accepted);

      await viewModel.start();

      expect(navigation.calls.single.method, 'offAllNamed');
      expect(navigation.calls.single.route, route);
      expect(viewModel.state.value, isA<ViewLoading<void>>());
    });
  }

  test('a failure shows the error, and Retry tries again', () async {
    when(() => eligibility.check())
        .thenAnswer((_) async => const Err<Eligibility>(NetworkFailure()));

    await viewModel.start();

    final state = viewModel.state.value;
    expect(state, isA<ViewFailure<void>>());
    expect((state as ViewFailure<void>).failure, isA<NetworkFailure>());
    expect(navigation.calls, isEmpty);

    server(accepted: true);
    final retry = viewModel.start();
    expect(viewModel.state.value, isA<ViewLoading<void>>());
    await retry;

    expect(navigation.calls.single.route, Routes.home);
  });

  test('onReady starts', () async {
    server(accepted: true);

    viewModel.onReady();
    await pumpEventQueue();

    expect(navigation.calls.single.route, Routes.home);
  });

  test('Sign out ends the session and goes to Welcome', () async {
    await viewModel.signOut();

    expect(session.signOuts, <bool>[false]);
    expect(session.isAuthenticated, isFalse);
    expect(navigation.calls.single.route, Routes.welcome);
    expect(navigation.calls.single.method, 'offAllNamed');
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/core/config/feature_flags.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/account.dart';
import 'package:foresight/data/models/app_config.dart';
import 'package:foresight/data/models/eligibility.dart';
import 'package:foresight/data/repositories/account_repository.dart';
import 'package:foresight/data/repositories/config_repository.dart';
import 'package:foresight/data/repositories/eligibility_repository.dart';
import 'package:foresight/domain/onboarding_flow.dart';
import 'package:foresight/modules/age_risk/age_risk_view_model.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/fake_navigation_service.dart';
import '../../helpers/fake_session_manager.dart';
import '../../helpers/recording_analytics_service.dart';

class _Config extends Mock implements ConfigRepository;

class _Eligibility extends Mock implements EligibilityRepository;

class _Account extends Mock implements AccountRepository;

const _texts = LegalDisclosures(
  version: 'v2',
  howContractsWork: 'How contracts work text',
  riskDisclosure: 'Risk text',
);

void main() {
  final today = DateTime(2026, 12, 12, 15, 30);
  final adult = DateTime(2008, 12, 12);
  final minor = DateTime(2008, 12, 13);
  late _Config config;
  late _Eligibility eligibility;
  late _Account account;
  late FakeSessionManager session;
  late FakeNavigationService navigation;
  late RecordingAnalyticsService analytics;
  late AgeRiskViewModel viewModel;

  setUpAll(() => registerFallbackValue(DateTime(2000)));

  void serve({int minimumAge = 18}) {
    when(() => config.load(refresh: any(named: 'refresh'))).thenAnswer(
      (_) async => const Ok<AppConfig>(
        AppConfig(featureFlags: FeatureFlags(), disclosures: _texts),
      ),
    );
    when(() => eligibility.check()).thenAnswer(
      (_) async => Ok<Eligibility>(
        Eligibility(
          practiceAllowed: true,
          realMoneyAllowed: false,
          minimumAge: minimumAge,
        ),
      ),
    );
  }

  void consentAnswers(String acceptedVersion, {String current = 'v2'}) {
    when(() => account.acceptDisclosures('v2')).thenAnswer(
      (_) async => Ok<Disclosures>(
        Disclosures(currentVersion: current, acceptedVersion: acceptedVersion),
      ),
    );
  }

  setUp(() {
    config = _Config();
    eligibility = _Eligibility();
    account = _Account();
    session = FakeSessionManager(isAuthenticated: true);
    navigation = FakeNavigationService();
    analytics = RecordingAnalyticsService();
    viewModel = AgeRiskViewModel(
      config: config,
      eligibility: eligibility,
      account: account,
      flow: OnboardingFlow(
        eligibility: eligibility,
        account: account,
        session: session,
      ),
      navigation: navigation,
      analytics: analytics,
      now: () => today,
    );
  });

  tearDown(() => session.close());

  Future<void> ready({int minimumAge = 18}) async {
    serve(minimumAge: minimumAge);
    await viewModel.load();
  }

  group('load', () {
    test('shows the server texts and minimum age', () async {
      expect(viewModel.state.value, isA<ViewLoading<AgeRiskContent>>());

      await ready(minimumAge: 21);

      final state = viewModel.state.value as ViewData<AgeRiskContent>;
      expect(state.data.disclosures, same(_texts));
      expect(state.data.minimumAge, 21);
      verify(() => config.load()).called(1);
    });

    test('a config or eligibility failure is the failure state', () async {
      serve();
      when(() => config.load(refresh: any(named: 'refresh')))
          .thenAnswer((_) async => const Err<AppConfig>(NetworkFailure()));
      await viewModel.load();
      expect(
        (viewModel.state.value as ViewFailure<AgeRiskContent>).failure,
        isA<NetworkFailure>(),
      );

      serve();
      when(() => eligibility.check())
          .thenAnswer((_) async => const Err<Eligibility>(ServerFailure()));
      await viewModel.load();
      expect(
        (viewModel.state.value as ViewFailure<AgeRiskContent>).failure,
        isA<ServerFailure>(),
      );
    });

    test('onReady loads', () async {
      serve();

      viewModel.onReady();
      await pumpEventQueue();

      expect(viewModel.state.value, isA<ViewData<AgeRiskContent>>());
    });
  });

  group('the form', () {
    test(
      'Continue needs the texts, a date of birth, the age and the tick',
      () async {
        expect(viewModel.canContinue, isFalse);
        await ready();
        expect(viewModel.canContinue, isFalse);

        viewModel.setDateOfBirth(adult);
        expect(viewModel.canContinue, isFalse);
        viewModel.understood.value = true;
        expect(viewModel.canContinue, isTrue);

        viewModel.setDateOfBirth(minor);
        expect(viewModel.underAge, isTrue);
        expect(viewModel.canContinue, isFalse);
      },
    );

    test('the age counts from today, with the regional minimum', () async {
      await ready(minimumAge: 21);
      viewModel.setDateOfBirth(DateTime(2005, 12, 12));
      expect(viewModel.underAge, isFalse);

      viewModel.setDateOfBirth(DateTime(2005, 12, 13));
      expect(viewModel.underAge, isTrue);
    });

    test('nothing is under age before a date or the texts', () {
      expect(viewModel.underAge, isFalse);
      viewModel.setDateOfBirth(minor);
      expect(viewModel.underAge, isFalse, reason: 'no minimum age yet');
    });

    test('a date of birth keeps the day only and clears old errors', () async {
      await ready();
      viewModel
        ..serverUnderAge.value = true
        ..submitErrorKey.value = 'failure.network'
        ..setDateOfBirth(DateTime(2000, 1, 2, 23, 59));

      expect(viewModel.dateOfBirth.value, DateTime(2000, 1, 2));
      expect(viewModel.serverUnderAge.value, isFalse);
      expect(viewModel.submitErrorKey.value, isNull);
    });

    test('the picker offers 120 years back to today', () async {
      await ready();

      expect(viewModel.today, DateTime(2026, 12, 12));
      expect(viewModel.firstPickerDate, DateTime(1906));
      expect(viewModel.initialPickerDate, DateTime(2008, 12, 12));
      viewModel.setDateOfBirth(DateTime(1990, 5, 6));
      expect(viewModel.initialPickerDate, DateTime(1990, 5, 6));
    });

    test('defaults to the wall clock', () {
      final real = AgeRiskViewModel(
        config: config,
        eligibility: eligibility,
        account: account,
        flow: OnboardingFlow(
          eligibility: eligibility,
          account: account,
          session: session,
        ),
        navigation: navigation,
        analytics: analytics,
      );
      final now = DateTime.now();

      expect(real.today, DateTime(now.year, now.month, now.day));
    });
  });

  group('submit', () {
    Future<void> fillIn() async {
      await ready();
      viewModel
        ..setDateOfBirth(adult)
        ..understood.value = true;
    }

    test('saves the date of birth, then the consent, then goes Home', () async {
      await fillIn();
      when(() => account.setDateOfBirth(adult))
          .thenAnswer((_) async => const Ok<void>(null));
      consentAnswers('v2');

      final submitting = viewModel.submit();
      expect(viewModel.submitting.value, isTrue);
      expect(viewModel.canContinue, isFalse);
      await submitting;

      verifyInOrder(<void Function()>[
        () => account.setDateOfBirth(adult),
        () => account.acceptDisclosures('v2'),
      ]);
      expect(session.hasAcceptedCurrentDisclosures, isTrue);
      expect(analytics.names, <String>['disclosures_accepted']);
      expect(navigation.calls.single.method, 'offAllNamed');
      expect(navigation.calls.single.route, Routes.home);
      expect(viewModel.submitting.value, isFalse);
    });

    test('does nothing until the form is complete', () async {
      await ready();

      await viewModel.submit();

      verifyNever(() => account.setDateOfBirth(any()));
    });

    test('the server saying under age shows the under-age state', () async {
      await fillIn();
      when(() => account.setDateOfBirth(adult))
          .thenAnswer((_) async => const Err<void>(ValidationFailure()));

      await viewModel.submit();

      expect(viewModel.serverUnderAge.value, isTrue);
      expect(viewModel.underAge, isTrue);
      expect(viewModel.canContinue, isFalse);
      verifyNever(() => account.acceptDisclosures(any()));
      expect(navigation.calls, isEmpty);
    });

    test('a failure saving the date of birth shows its message', () async {
      await fillIn();
      when(() => account.setDateOfBirth(adult))
          .thenAnswer((_) async => const Err<void>(NetworkFailure()));

      await viewModel.submit();

      expect(viewModel.submitErrorKey.value, 'failure.network');
      verifyNever(() => account.acceptDisclosures(any()));
      expect(viewModel.submitting.value, isFalse);
    });

    test('a failure saving the consent shows its message', () async {
      await fillIn();
      when(() => account.setDateOfBirth(adult))
          .thenAnswer((_) async => const Ok<void>(null));
      when(() => account.acceptDisclosures('v2'))
          .thenAnswer((_) async => const Err<Disclosures>(ServerFailure()));

      await viewModel.submit();

      expect(viewModel.submitErrorKey.value, 'failure.server');
      expect(session.hasAcceptedCurrentDisclosures, isFalse);
      expect(navigation.calls, isEmpty);
    });

    test(
      'texts changed meanwhile: shows the new ones to accept again',
      () async {
        await fillIn();
        when(() => account.setDateOfBirth(adult))
            .thenAnswer((_) async => const Ok<void>(null));
        consentAnswers('v2', current: 'v3');

        await viewModel.submit();
        await pumpEventQueue();

        expect(
          viewModel.submitErrorKey.value,
          'age_risk.error_version_changed',
        );
        expect(viewModel.understood.value, isFalse);
        expect(session.hasAcceptedCurrentDisclosures, isFalse);
        verify(() => config.load(refresh: true)).called(1);
        expect(navigation.calls, isEmpty);
      },
    );
  });

  test('Delete account opens account deletion', () {
    viewModel.deleteAccount();

    expect(navigation.calls.single.method, 'toNamed');
    expect(navigation.calls.single.route, Routes.accountDeletion);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/core/config/feature_flags.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/models/account.dart';
import 'package:foresight/data/models/app_config.dart';
import 'package:foresight/data/models/eligibility.dart';
import 'package:foresight/data/repositories/account_repository.dart';
import 'package:foresight/data/repositories/config_repository.dart';
import 'package:foresight/data/repositories/eligibility_repository.dart';
import 'package:foresight/domain/onboarding_flow.dart';
import 'package:foresight/modules/age_risk/age_risk_view.dart';
import 'package:foresight/modules/age_risk/age_risk_view_model.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/fake_navigation_service.dart';
import '../../helpers/fake_session_manager.dart';
import '../../helpers/recording_analytics_service.dart';
import '../../helpers/screen_harness.dart';

class _Config extends Mock implements ConfigRepository;

class _Eligibility extends Mock implements EligibilityRepository;

class _Account extends Mock implements AccountRepository;

void main() {
  late _Config config;
  late _Eligibility eligibility;
  late _Account account;
  late FakeSessionManager session;
  late FakeNavigationService navigation;
  late AgeRiskViewModel viewModel;

  setUpAll(() => registerFallbackValue(DateTime(2000)));

  setUp(() {
    config = _Config();
    eligibility = _Eligibility();
    account = _Account();
    session = FakeSessionManager(isAuthenticated: true);
    navigation = FakeNavigationService();
    when(() => eligibility.check()).thenAnswer(
      (_) async => const Ok<Eligibility>(
        Eligibility(practiceAllowed: true, realMoneyAllowed: false),
      ),
    );
  });

  tearDown(() async {
    Get.reset();
    await session.close();
  });

  Future<void> open(
    WidgetTester tester, {
    Result<AppConfig>? answer,
    double textScale = 1,
  }) async {
    when(() => config.load(refresh: any(named: 'refresh'))).thenAnswer(
      (_) async =>
          answer ??
          const Ok<AppConfig>(
            AppConfig(
              featureFlags: FeatureFlags(),
              disclosures: LegalDisclosures(
                version: 'v1',
                howContractsWork: 'Contracts text from the server',
                riskDisclosure: 'Risk text from the server',
              ),
            ),
          ),
    );
    viewModel = Get.put<AgeRiskViewModel>(
      AgeRiskViewModel(
        config: config,
        eligibility: eligibility,
        account: account,
        flow: OnboardingFlow(
          eligibility: eligibility,
          account: account,
          session: session,
        ),
        navigation: navigation,
        analytics: RecordingAnalyticsService(),
        now: () => DateTime(2026, 12, 12),
      ),
    );
    await pumpScreen(tester, const AgeRiskView(), textScale: textScale);
    await tester.pump();
  }

  FilledButton continueButton(WidgetTester tester) => tester
      .widget<FilledButton>(find.widgetWithText(FilledButton, 'Continue'));

  testWidgets('shows the server texts; Continue waits for a valid form', (
    tester,
  ) async {
    when(() => account.setDateOfBirth(any()))
        .thenAnswer((_) async => const Ok<void>(null));
    when(() => account.acceptDisclosures('v1')).thenAnswer(
      (_) async => const Ok<Disclosures>(
        Disclosures(currentVersion: 'v1', acceptedVersion: 'v1'),
      ),
    );
    await open(tester);
    await expectAccessibleScreen(tester);

    expect(find.text('Contracts text from the server'), findsOneWidget);
    expect(find.text('Risk text from the server'), findsOneWidget);
    expect(continueButton(tester).enabled, isFalse);

    viewModel.setDateOfBirth(DateTime(2000, 6, 15));
    await tester.pump();
    expect(find.text('Jun 15, 2000'), findsOneWidget);
    final date = tester.getSemantics(find.text('Jun 15, 2000'));
    expect(date, isSemantics(isButton: true, hasTapAction: true));
    expect(date.label, contains('Date of birth'));
    expect(date.label, contains('Jun 15, 2000'));
    await tester.ensureVisible(find.byType(Checkbox));
    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    expect(continueButton(tester).enabled, isTrue);

    await tester.ensureVisible(find.text('Continue'));
    await tester.pumpAndSettle();
    await expectAccessibleScreen(tester);
    await tester.tap(find.text('Continue'));
    await tester.pump();
    expect(navigation.calls.single.route, Routes.home);
  });

  testWidgets('the date field opens a picker that sets the date', (
    tester,
  ) async {
    await open(tester);

    final field = find.widgetWithText(InputDecorator, 'Date of birth');
    await tester.ensureVisible(field);
    expect(
      tester.getSemantics(find.text('Date of birth')),
      isSemantics(label: 'Date of birth', isButton: true, hasTapAction: true),
    );
    await tester.tap(field);
    await tester.pumpAndSettle();
    expect(find.text('Choose your date of birth'), findsOneWidget);
    await tester.enterText(
      find.descendant(
        of: find.byType(Dialog),
        matching: find.byType(TextField),
      ),
      '06/15/2000',
    );
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    expect(viewModel.dateOfBirth.value, DateTime(2000, 6, 15));
  });

  testWidgets('under age: the message and a way to delete the account, at '
      '200% text', (tester) async {
    await open(tester, textScale: 2);

    viewModel.setDateOfBirth(DateTime(2010));
    await tester.pump();

    expect(
      find.text('You need to be at least 18 to use Foresight.'),
      findsOneWidget,
    );
    await tester.ensureVisible(find.text('Delete account'));
    await tester.tap(find.text('Delete account'));
    expect(navigation.calls.single.route, Routes.accountDeletion);
  });

  testWidgets('a submit error shows above Continue', (tester) async {
    await open(tester);

    viewModel.submitErrorKey.value = 'age_risk.error_version_changed';
    await tester.pump();

    expect(find.textContaining('just been updated'), findsOneWidget);
  });

  testWidgets('a failure offers Retry', (tester) async {
    await open(tester, answer: const Err<AppConfig>(ServerFailure()));

    expect(find.textContaining('on our side'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    await tester.pump();
    verify(() => config.load()).called(2);
  });
}

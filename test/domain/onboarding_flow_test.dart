import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/models/account.dart';
import 'package:foresight/data/models/eligibility.dart';
import 'package:foresight/data/repositories/account_repository.dart';
import 'package:foresight/data/repositories/eligibility_repository.dart';
import 'package:foresight/domain/onboarding_flow.dart';
import 'package:mocktail/mocktail.dart';

import '../helpers/fake_session_manager.dart';

class _Eligibility extends Mock implements EligibilityRepository;

class _Account extends Mock implements AccountRepository;

Account _accountWith({required bool accepted, bool isPro = false}) => Account(
  id: 'usr_test',
  region: 'IN',
  isPro: isPro,
  disclosures: Disclosures(
    currentVersion: 'v2',
    acceptedVersion: accepted ? 'v2' : 'v1',
  ),
);

void main() {
  late _Eligibility eligibility;
  late _Account account;
  late FakeSessionManager session;
  late OnboardingFlow flow;

  void eligible({bool practice = true, bool realMoney = false}) {
    when(() => eligibility.check()).thenAnswer(
      (_) async => Ok<Eligibility>(
        Eligibility(practiceAllowed: practice, realMoneyAllowed: realMoney),
      ),
    );
  }

  void accountIs(Account value) {
    when(() => account.me()).thenAnswer((_) async => Ok<Account>(value));
  }

  setUp(() {
    eligibility = _Eligibility();
    account = _Account();
    session = FakeSessionManager(isAuthenticated: true);
    flow = OnboardingFlow(
      eligibility: eligibility,
      account: account,
      session: session,
    );
  });

  tearDown(() => session.close());

  Future<Object> next() async => switch (await flow.next()) {
    Ok(:final value) => value,
    Err(:final failure) => failure,
  };

  test('a late profile cannot admit a replacement session', () async {
    eligible();
    when(() => account.me()).thenAnswer((_) async {
      session.sessionGeneration++;
      return Ok<Account>(_accountWith(accepted: true, isPro: true));
    });
    expect(await next(), isA<UnauthorizedFailure>());
    expect(session.isPro, isFalse);
    expect(session.hasAcceptedCurrentDisclosures, isFalse);
  });

  test('an eligibility failure stops the flow', () async {
    when(() => eligibility.check())
        .thenAnswer((_) async => const Err<Eligibility>(NetworkFailure()));

    expect(await next(), isA<NetworkFailure>());
    verifyNever(() => account.me());
    expect(session.hasAcceptedCurrentDisclosures, isFalse);
  });

  test(
    'practice not allowed goes to Region check without the account',
    () async {
      session.isRealMoneyEligible = true;
      eligible(practice: false);

      expect(await next(), OnboardingStep.regionCheck);
      expect(session.isRealMoneyEligible, isFalse);
      verifyNever(() => account.me());
    },
  );

  test(
    'an account failure stops the flow after applying eligibility',
    () async {
      eligible(realMoney: true);
      when(() => account.me())
          .thenAnswer((_) async => const Err<Account>(UnauthorizedFailure()));

      expect(await next(), isA<UnauthorizedFailure>());
      expect(session.isRealMoneyEligible, isTrue);
      expect(session.hasAcceptedCurrentDisclosures, isFalse);
    },
  );

  test('accepted disclosures finish onboarding and apply the state', () async {
    eligible();
    accountIs(_accountWith(accepted: true, isPro: true));

    expect(await next(), OnboardingStep.done);
    expect(session.hasAcceptedCurrentDisclosures, isTrue);
    expect(session.isPro, isTrue);
    expect(session.isRealMoneyEligible, isFalse);
  });

  test('without real money, Region check explains practice first', () async {
    eligible();
    accountIs(_accountWith(accepted: false));

    expect(await next(), OnboardingStep.regionCheck);
    expect(session.hasAcceptedCurrentDisclosures, isFalse);
  });

  test('with real money available, straight to Age and risk', () async {
    eligible(realMoney: true);
    accountIs(_accountWith(accepted: false));

    expect(await next(), OnboardingStep.ageRisk);
    expect(session.isRealMoneyEligible, isTrue);
  });

  test('an older acceptance is asked again', () async {
    session.hasAcceptedCurrentDisclosures = true;
    eligible();
    accountIs(_accountWith(accepted: false));

    expect(await next(), OnboardingStep.regionCheck);
    expect(session.hasAcceptedCurrentDisclosures, isFalse);
  });

  group('disclosuresAccepted', () {
    test('the current version completes onboarding', () {
      expect(
        flow.disclosuresAccepted(
          const Disclosures(currentVersion: 'v2', acceptedVersion: 'v2'),
        ),
        isTrue,
      );
      expect(session.hasAcceptedCurrentDisclosures, isTrue);
    });

    test('another version does not', () {
      session.hasAcceptedCurrentDisclosures = true;

      expect(
        flow.disclosuresAccepted(
          const Disclosures(currentVersion: 'v3', acceptedVersion: 'v2'),
        ),
        isFalse,
      );
      expect(session.hasAcceptedCurrentDisclosures, isFalse);
    });
  });
}

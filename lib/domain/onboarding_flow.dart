import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/models/account.dart';
import 'package:foresight/data/models/eligibility.dart';
import 'package:foresight/data/repositories/account_repository.dart';
import 'package:foresight/data/repositories/eligibility_repository.dart';

/// Where a signed-in user goes next.
enum OnboardingStep {
  /// Practice is not allowed in the user's region, or the disclosures are not
  /// accepted and real money is not available: Region check explains which.
  regionCheck,

  /// The current disclosures are not accepted yet.
  ageRisk,

  /// Onboarding is complete.
  done,
}

/// Decides the next onboarding step from the server's answers and applies
/// them to the session. The server decides; the app only follows.
final class OnboardingFlow {
  const OnboardingFlow({
    required this._eligibility,
    required this._account,
    required this._session,
  });

  final EligibilityRepository _eligibility;
  final AccountRepository _account;
  final SessionManager _session;

  Future<Result<OnboardingStep>> next() async {
    final generation = _session.sessionGeneration;
    final Eligibility eligibility;
    switch (await _eligibility.check()) {
      case Ok(:final value):
        eligibility = value;
      case Err(:final failure):
        return Err<OnboardingStep>(failure);
    }
    if (_session.sessionGeneration != generation) {
      return const Err<OnboardingStep>(UnauthorizedFailure());
    }
    _session.applyServerState(
      isRealMoneyEligible: eligibility.realMoneyAllowed,
    );
    if (!eligibility.practiceAllowed) {
      _session.applyServerState(hasAcceptedCurrentDisclosures: false);
      return const Ok<OnboardingStep>(OnboardingStep.regionCheck);
    }

    final Account account;
    switch (await _account.me()) {
      case Ok(:final value):
        account = value;
      case Err(:final failure):
        return Err<OnboardingStep>(failure);
    }
    if (_session.sessionGeneration != generation) {
      return const Err<OnboardingStep>(UnauthorizedFailure());
    }
    final accepted = account.disclosures.acceptedCurrent;
    _session.applyServerState(
      hasAcceptedCurrentDisclosures: accepted,
      isPro: account.isPro,
    );
    if (accepted) return const Ok<OnboardingStep>(OnboardingStep.done);
    // Without real money, Region check first explains practice mode.
    return Ok<OnboardingStep>(
      eligibility.realMoneyAllowed
          ? OnboardingStep.ageRisk
          : OnboardingStep.regionCheck,
    );
  }

  /// Applies the server's answer to accepting the disclosures. True when they
  /// are now the current ones, which completes onboarding.
  bool disclosuresAccepted(Disclosures disclosures) {
    final accepted = disclosures.acceptedCurrent;
    _session.applyServerState(hasAcceptedCurrentDisclosures: accepted);
    return accepted;
  }
}

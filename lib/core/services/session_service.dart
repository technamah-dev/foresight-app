/// What the route middlewares need to know about the current user.
/// The server decides every value; the app only mirrors its last answer.
abstract interface class SessionService {
  bool get isAuthenticated;

  /// Age and risk disclosures accepted for the current legal version.
  bool get hasAcceptedCurrentDisclosures;

  /// Server-side eligibility for real-money trading. False until the server
  /// says otherwise.
  bool get isRealMoneyEligible;

  bool get isPro;
}

// TODO(sprint-1): replace with the secure-storage session.
/// Sprint 0 stand-in: nobody is signed in.
final class SignedOutSessionService implements SessionService {
  const SignedOutSessionService();

  @override
  bool get isAuthenticated => false;

  @override
  bool get hasAcceptedCurrentDisclosures => false;

  @override
  bool get isRealMoneyEligible => false;

  @override
  bool get isPro => false;
}

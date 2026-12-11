import 'package:foresight/core/services/session_service.dart';

/// Mutable session for tests. Defaults to a signed-out user.
class FakeSessionService implements SessionService {
  FakeSessionService({
    this.isAuthenticated = false,
    this.hasAcceptedCurrentDisclosures = false,
    this.isRealMoneyEligible = false,
    this.isPro = false,
  });

  @override
  bool isAuthenticated;

  @override
  bool hasAcceptedCurrentDisclosures;

  @override
  bool isRealMoneyEligible;

  @override
  bool isPro;
}

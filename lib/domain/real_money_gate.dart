import 'package:foresight/core/config/feature_flags.dart';
import 'package:foresight/core/security/rasp_service.dart';
import 'package:foresight/core/services/session_service.dart';

/// Whether Phase 2 shows and acts. Every real-money entry point and action
/// asks it; the Phase 2 routes' middlewares enforce the same rules.
final class RealMoneyGate {
  const RealMoneyGate({
    required this._flags,
    required this._session,
    required this._rasp,
  });

  final FeatureFlagService _flags;
  final SessionService _session;
  final RaspService _rasp;

  /// The `realMoneyTrading` flag (the server's, allowed by `RealMoneyGuard`)
  /// and the server's eligibility.
  bool get isOpen =>
      _flags.isEnabled(Feature.realMoneyTrading) &&
      _session.isRealMoneyEligible;

  /// Open, on a device that is not compromised: build prompt §9 blocks every
  /// real-money action on one.
  bool get canAct => isOpen && !_rasp.isCompromised;
}

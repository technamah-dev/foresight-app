import 'package:foresight/core/config/feature_flags.dart';
import 'package:foresight/core/config/flavor.dart';
import 'package:foresight/core/security/rasp_service.dart';
import 'package:foresight/domain/real_money_gate.dart';

import 'fake_rasp_service.dart';
import 'fake_session_service.dart';

/// A real [RealMoneyGate] over a build that allows real money. It is open
/// unless a test turns the [flag] off, makes the user not [eligible] or
/// passes a [rasp] that finds the device compromised.
RealMoneyGate realMoneyGate({
  bool flag = true,
  bool eligible = true,
  RaspService? rasp,
}) => RealMoneyGate(
  flags: FeatureFlagService(
    flavor: Flavor.staging,
    realMoneyAllowedByBuild: true,
  )..remote = FeatureFlags(realMoneyTrading: flag),
  session: FakeSessionService(isRealMoneyEligible: eligible),
  rasp: rasp ?? FakeRaspService(),
);

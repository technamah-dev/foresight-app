import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/config/feature_flags.dart';
import 'package:foresight/core/config/flavor.dart';
import 'package:foresight/core/security/rasp_service.dart';
import 'package:foresight/domain/real_money_gate.dart';

import '../helpers/fake_rasp_service.dart';
import '../helpers/fake_session_service.dart';

RealMoneyGate _gate({
  bool build = true,
  bool flag = true,
  bool eligible = true,
  Set<SecuritySignal>? detected,
}) => RealMoneyGate(
  flags: FeatureFlagService(
    flavor: Flavor.staging,
    realMoneyAllowedByBuild: build,
  )..remote = FeatureFlags(realMoneyTrading: flag),
  session: FakeSessionService(isRealMoneyEligible: eligible),
  rasp: FakeRaspService(detected: detected),
);

void main() {
  test("the flag and the server's eligibility open it; a clean device can "
      'act', () {
    final gate = _gate();

    expect(gate.isOpen, isTrue);
    expect(gate.canAct, isTrue);
  });

  test('closed with the flag off, for an eligible user too', () {
    final gate = _gate(flag: false);

    expect(gate.isOpen, isFalse);
    expect(gate.canAct, isFalse);
  });

  test('closed in a build RealMoneyGuard keeps locked, whatever the server '
      'says', () {
    final gate = _gate(build: false);

    expect(gate.isOpen, isFalse);
    expect(gate.canAct, isFalse);
  });

  test('closed for a user the server finds not eligible', () {
    final gate = _gate(eligible: false);

    expect(gate.isOpen, isFalse);
    expect(gate.canAct, isFalse);
  });

  test('a compromised device sees it, but cannot act', () {
    for (final signal in compromisingSignals) {
      final gate = _gate(detected: <SecuritySignal>{signal});

      expect(gate.isOpen, isTrue, reason: signal.name);
      expect(gate.canAct, isFalse, reason: signal.name);
    }
  });

  test('a signal that does not compromise the device does not block', () {
    final gate = _gate(detected: <SecuritySignal>{SecuritySignal.simulator});

    expect(gate.canAct, isTrue);
  });
}

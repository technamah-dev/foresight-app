import 'dart:collection';

import 'package:foresight/core/security/biometric_service.dart';

/// Biometrics for tests: settable availability; [authenticate] returns the
/// queued results in order, then [fallbackResult].
class FakeBiometricService implements BiometricService {
  FakeBiometricService({
    this.available = true,
    Iterable<BiometricResult> results = const <BiometricResult>[],
    this.fallbackResult = BiometricResult.success,
  }) : results = Queue<BiometricResult>.of(results);

  bool? available;
  final Queue<BiometricResult> results;
  BiometricResult fallbackResult;

  final List<BiometricReason> reasons = <BiometricReason>[];
  int isAvailableCalls = 0;

  @override
  Future<bool?> isAvailable() async {
    isAvailableCalls++;
    return available;
  }

  @override
  Future<BiometricResult> authenticate(BiometricReason reason) async {
    reasons.add(reason);
    return results.isEmpty ? fallbackResult : results.removeFirst();
  }
}

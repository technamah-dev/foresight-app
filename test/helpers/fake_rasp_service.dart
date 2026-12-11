import 'dart:async';

import 'package:foresight/core/security/rasp_service.dart';

/// RASP for tests: settable status and detected signals; [emit] records a
/// signal and sends it on [signals] the first time.
class FakeRaspService implements RaspService {
  FakeRaspService({
    this.status = RaspStatus.notConfigured,
    Set<SecuritySignal>? detected,
  }) : detected = detected ?? <SecuritySignal>{};

  @override
  RaspStatus status;

  @override
  final Set<SecuritySignal> detected;

  final StreamController<SecuritySignal> controller =
      StreamController<SecuritySignal>.broadcast();

  int startCalls = 0;

  @override
  Stream<SecuritySignal> get signals => controller.stream;

  @override
  bool get isCompromised => detected.any(compromisingSignals.contains);

  @override
  Future<void> start() async => startCalls++;

  void emit(SecuritySignal signal) {
    if (detected.add(signal)) controller.add(signal);
  }

  Future<void> close() => controller.close();
}

import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:foresight/core/security/app_lock_service.dart';
import 'package:foresight/core/security/biometric_service.dart';
import 'package:get/get.dart';

/// App lock for tests: an [RxBool] you can flip, recorded calls and a
/// configurable [unlockResult] (success clears [isLocked]).
class FakeAppLockService implements AppLockService {
  FakeAppLockService({
    bool locked = false,
    this.isEnabled = true,
    this.timeout = const Duration(minutes: 5),
    this.unlockResult = BiometricResult.success,
  }) : isLocked = locked.obs;

  @override
  final RxBool isLocked;

  @override
  bool isEnabled;

  @override
  Duration timeout;

  BiometricResult unlockResult;

  int initCalls = 0;
  int unlockCalls = 0;
  final List<bool> setEnabledCalls = <bool>[];
  final List<AppLifecycleState> lifecycleStates = <AppLifecycleState>[];

  @override
  Future<void> init() async => initCalls++;

  @override
  Future<BiometricResult> unlock() async {
    unlockCalls++;
    if (unlockResult == BiometricResult.success ||
        unlockResult == BiometricResult.unavailable) {
      isLocked.value = false;
    }
    return unlockResult;
  }

  @override
  Future<void> setEnabled({required bool enabled}) async {
    setEnabledCalls.add(enabled);
    isEnabled = enabled;
    if (!enabled) isLocked.value = false;
  }

  @override
  void handleLifecycle(AppLifecycleState state) => lifecycleStates.add(state);
}

import 'package:foresight/core/security/app_lock_service.dart';
import 'package:foresight/core/security/biometric_service.dart';
import 'package:get/get.dart';

/// Drives the lock overlay. It never prompts on its own (no prompt in
/// `onReady`): a user who cancels must not be asked again in a loop.
class AppLockViewModel extends GetxController {
  AppLockViewModel({required AppLockService lock}) : _lock = lock;

  final AppLockService _lock;

  RxBool get isLocked => _lock.isLocked;

  final isBusy = false.obs;

  /// Translation key of the last error, or null.
  final errorKey = RxnString();

  Future<void> unlock() async {
    if (isBusy.value) return;
    isBusy.value = true;
    errorKey.value = null;
    try {
      final result = await _lock.unlock();
      errorKey.value = switch (result) {
        BiometricResult.lockedOut => 'app_lock.locked_out',
        BiometricResult.failed => 'app_lock.failed',
        BiometricResult.success ||
        BiometricResult.cancelled ||
        BiometricResult.unavailable => null,
      };
    } finally {
      isBusy.value = false;
    }
  }
}

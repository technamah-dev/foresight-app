import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/security/biometric_service.dart';
import 'package:foresight/modules/app_lock/app_lock_view_model.dart';

import '../../helpers/fake_app_lock_service.dart';

/// A lock whose prompt stays open until [gate] completes.
final class _GatedLock extends FakeAppLockService {
  _GatedLock() : super(locked: true);

  final Completer<BiometricResult> gate = Completer<BiometricResult>();

  @override
  Future<BiometricResult> unlock() {
    unlockCalls++;
    return gate.future;
  }
}

/// Breaks the "never throws" contract, to prove the busy flag recovers.
final class _ThrowingLock extends FakeAppLockService {
  _ThrowingLock() : super(locked: true);

  @override
  Future<BiometricResult> unlock() async => throw StateError('plugin crashed');
}

void main() {
  test('shows the service lock state itself', () {
    final lock = FakeAppLockService(locked: true);
    final viewModel = AppLockViewModel(lock: lock);

    expect(identical(viewModel.isLocked, lock.isLocked), isTrue);
    expect(viewModel.isBusy.value, isFalse);
    expect(viewModel.errorKey.value, isNull);
  });

  test('never prompts on its own', () async {
    final lock = FakeAppLockService(locked: true);
    final viewModel = AppLockViewModel(lock: lock)
      ..onInit()
      ..onReady();
    await pumpEventQueue();

    expect(lock.unlockCalls, 0);
    viewModel.onClose();
  });

  test('maps every result to its error key', () async {
    const expected = <BiometricResult, String?>{
      BiometricResult.success: null,
      BiometricResult.cancelled: null,
      BiometricResult.unavailable: null,
      BiometricResult.lockedOut: 'app_lock.locked_out',
      BiometricResult.failed: 'app_lock.failed',
    };
    expect(expected.keys.toSet(), BiometricResult.values.toSet());

    for (final MapEntry(key: result, value: key) in expected.entries) {
      final lock = FakeAppLockService(locked: true, unlockResult: result);
      final viewModel = AppLockViewModel(lock: lock);

      await viewModel.unlock();

      expect(viewModel.errorKey.value, key, reason: '$result');
      expect(viewModel.isBusy.value, isFalse, reason: '$result');
      expect(lock.unlockCalls, 1, reason: '$result');
    }
  });

  test('busy while the prompt is open; another tap does nothing', () async {
    final lock = _GatedLock();
    final viewModel = AppLockViewModel(lock: lock);

    final first = viewModel.unlock();
    expect(viewModel.isBusy.value, isTrue);

    await viewModel.unlock();
    expect(lock.unlockCalls, 1);

    lock.gate.complete(BiometricResult.success);
    await first;
    expect(viewModel.isBusy.value, isFalse);
  });

  test('a new attempt clears the previous error at once', () async {
    final lock = _GatedLock();
    final viewModel = AppLockViewModel(lock: lock);
    viewModel.errorKey.value = 'app_lock.failed';

    final attempt = viewModel.unlock();
    expect(viewModel.errorKey.value, isNull);

    lock.gate.complete(BiometricResult.cancelled);
    await attempt;
    expect(viewModel.errorKey.value, isNull);
  });

  test('busy is cleared even if the service throws', () async {
    final viewModel = AppLockViewModel(lock: _ThrowingLock());

    await expectLater(viewModel.unlock(), throwsStateError);

    expect(viewModel.isBusy.value, isFalse);
  });

  test('a lock lifted without a prompt drops the stale error', () async {
    final lock = FakeAppLockService(
      locked: true,
      unlockResult: BiometricResult.lockedOut,
    );
    final viewModel = AppLockViewModel(lock: lock)..onInit();
    await viewModel.unlock();
    expect(viewModel.errorKey.value, 'app_lock.locked_out');

    // Signed out or expired while locked.
    lock.isLocked.value = false;
    await pumpEventQueue();

    expect(viewModel.errorKey.value, isNull);
    viewModel.onClose();
  });

  test('stops watching the lock once closed', () async {
    final lock = FakeAppLockService(
      locked: true,
      unlockResult: BiometricResult.failed,
    );
    final viewModel = AppLockViewModel(lock: lock)..onInit();
    await viewModel.unlock();

    viewModel.onClose();
    lock.isLocked.value = false;
    await pumpEventQueue();

    expect(viewModel.errorKey.value, 'app_lock.failed');
  });
}

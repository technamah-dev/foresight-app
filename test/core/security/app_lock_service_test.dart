import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/security/app_lock_service.dart';
import 'package:foresight/core/security/biometric_service.dart';
import 'package:foresight/core/security/secure_storage_service.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:foresight/core/utils/logger.dart';

import '../../helpers/fake_biometric_service.dart';
import '../../helpers/fake_secure_storage_service.dart';
import '../../helpers/fake_session_manager.dart';
import '../../helpers/recording_logger.dart';

/// Biometrics whose prompt waits for [gate].
final class _GatedBiometrics extends FakeBiometricService {
  _GatedBiometrics() : super(results: const <BiometricResult>[]);

  Completer<BiometricResult> gate = Completer<BiometricResult>();

  @override
  Future<BiometricResult> authenticate(BiometricReason reason) {
    reasons.add(reason);
    return gate.future;
  }
}

final class _ThrowingBiometrics extends FakeBiometricService {
  @override
  Future<BiometricResult> authenticate(BiometricReason reason) async =>
      throw StateError('prompt crashed');
}

/// The real order of states when the app goes to the background.
const _background = <AppLifecycleState>[
  AppLifecycleState.inactive,
  AppLifecycleState.hidden,
  AppLifecycleState.paused,
];

/// The real order of states when it comes back.
const _foreground = <AppLifecycleState>[
  AppLifecycleState.hidden,
  AppLifecycleState.inactive,
  AppLifecycleState.resumed,
];

void main() {
  late FakeSessionManager session;
  late FakeBiometricService biometrics;
  late FakeSecureStorageService storage;
  late RecordingLogger logger;
  late DateTime now;
  // The boot clock; null (unreadable) unless a test sets it.
  Duration? boot;
  late List<DefaultAppLockService> created;

  setUp(() {
    session = FakeSessionManager(isAuthenticated: true);
    biometrics = FakeBiometricService();
    storage = FakeSecureStorageService();
    logger = RecordingLogger();
    now = DateTime.utc(2026, 12, 11, 9);
    boot = null;
    created = <DefaultAppLockService>[];
  });

  tearDown(() async {
    for (final service in created) {
      service.dispose();
    }
    await session.close();
  });

  DefaultAppLockService build({
    Duration defaultTimeout = const Duration(minutes: 5),
    BiometricService? biometricService,
    bool listenToLifecycle = false,
  }) {
    final service = DefaultAppLockService(
      session: session,
      biometrics: biometricService ?? biometrics,
      storage: storage,
      logger: logger,
      now: () => now,
      bootClock: () => boot,
      defaultTimeout: defaultTimeout,
      listenToLifecycle: listenToLifecycle,
    );
    created.add(service);
    return service;
  }

  /// A started service that is not locked (as after a fresh sign-in).
  Future<DefaultAppLockService> unlocked() async {
    session.isAuthenticated = false;
    final service = build();
    await service.init();
    session.isAuthenticated = true;
    return service;
  }

  void send(AppLockService service, List<AppLifecycleState> states) {
    states.forEach(service.handleLifecycle);
  }

  group('init', () {
    test('defaults: enabled, five minutes', () async {
      final service = build();

      await service.init();

      expect(service.isEnabled, isTrue);
      expect(service.timeout, const Duration(minutes: 5));
    });

    test('reads the stored settings', () async {
      storage.values
        ..[SecureKey.appLockEnabled] = 'false'
        ..[SecureKey.appLockTimeoutSeconds] = '60';
      final service = build();

      await service.init();

      expect(service.isEnabled, isFalse);
      expect(service.timeout, const Duration(seconds: 60));
    });

    test('an unusable stored timeout falls back to the default', () async {
      for (final stored in <String>['', 'ten', '0', '-30', '1.5']) {
        storage.values[SecureKey.appLockTimeoutSeconds] = stored;
        final service = build(defaultTimeout: const Duration(minutes: 2));

        await service.init();

        expect(service.timeout, const Duration(minutes: 2), reason: stored);
      }
    });

    test('anything but "false" keeps it enabled', () async {
      for (final stored in <String>['true', 'FALSE', 'no', '']) {
        storage.values[SecureKey.appLockEnabled] = stored;
        final service = build();

        await service.init();

        expect(service.isEnabled, isTrue, reason: stored);
      }
    });

    test('unreadable settings keep the safe defaults', () async {
      final service = DefaultAppLockService(
        session: session,
        biometrics: biometrics,
        storage: _ThrowingReadStorage(),
        logger: logger,
        listenToLifecycle: false,
      );
      created.add(service);

      await service.init();

      expect(service.isEnabled, isTrue);
      expect(service.timeout, const Duration(minutes: 5));
      expect(service.isLocked.value, isTrue);
      expect(logger.messagesAt(LogLevel.warning), <String>[
        'app lock settings unreadable: StateError',
      ]);
    });
  });

  group('cold start', () {
    test('locks a restored session when enabled and available', () async {
      final service = build();

      await service.init();

      expect(service.isLocked.value, isTrue);
    });

    test(
      'a failed availability check keeps the restored session locked',
      () async {
        biometrics.available = null;
        final service = build();
        await service.init();
        expect(service.isLocked.value, isTrue);
      },
    );

    test('never locks when disabled, signed out or unavailable', () async {
      Future<bool> lockedWith({
        bool enabled = true,
        bool signedIn = true,
        bool available = true,
      }) async {
        storage.values[SecureKey.appLockEnabled] = '$enabled';
        session.isAuthenticated = signedIn;
        biometrics.available = available;
        final service = build();
        await service.init();
        return service.isLocked.value;
      }

      expect(await lockedWith(enabled: false), isFalse);
      expect(await lockedWith(signedIn: false), isFalse);
      expect(await lockedWith(available: false), isFalse);
      expect(await lockedWith(), isTrue);
    });
  });

  group('background and resume', () {
    test('locks on resume once the timeout has passed', () async {
      final service = await unlocked();

      send(service, _background);
      now = now.add(const Duration(minutes: 5));
      send(service, _foreground);

      expect(service.isLocked.value, isTrue);
    });

    test('a shorter absence does not lock', () async {
      final service = await unlocked();

      send(service, _background);
      now = now.add(const Duration(minutes: 4, seconds: 59));
      send(service, _foreground);
      await pumpEventQueue();

      expect(service.isLocked.value, isFalse);
    });

    test(
      'locks before anything else runs, so no frame shows the app',
      () async {
        final service = await unlocked();
        send(service, _background);
        now = now.add(const Duration(hours: 1));

        service.handleLifecycle(AppLifecycleState.resumed);

        // Synchronously, with no await in between.
        expect(service.isLocked.value, isTrue);
      },
    );

    test('lifts the lock again when the device cannot authenticate', () async {
      final service = await unlocked();
      biometrics.available = false;

      send(service, _background);
      now = now.add(const Duration(minutes: 10));
      send(service, _foreground);
      await pumpEventQueue();

      expect(service.isLocked.value, isFalse);
    });

    test('never locks a signed-out user or when disabled', () async {
      final service = await unlocked();

      session.isAuthenticated = false;
      send(service, _background);
      now = now.add(const Duration(minutes: 10));
      send(service, _foreground);
      expect(service.isLocked.value, isFalse);

      session.isAuthenticated = true;
      await service.setEnabled(enabled: false);
      send(service, _background);
      now = now.add(const Duration(minutes: 10));
      send(service, _foreground);
      expect(service.isLocked.value, isFalse);
    });

    test('a wall clock set back locks', () async {
      final service = await unlocked();

      send(service, _background);
      now = now.subtract(const Duration(days: 1));
      send(service, _foreground);

      expect(service.isLocked.value, isTrue);
    });

    test(
      'the boot clock locks when the wall clock hides the absence',
      () async {
        boot = const Duration(hours: 3);
        final service = await unlocked();

        send(service, _background);
        // Ten minutes pass, but the wall clock is set to show only one.
        boot = boot! + const Duration(minutes: 10);
        now = now.add(const Duration(minutes: 1));
        send(service, _foreground);

        expect(service.isLocked.value, isTrue);
      },
    );

    test('a short absence on both clocks does not lock', () async {
      boot = const Duration(hours: 3);
      final service = await unlocked();

      send(service, _background);
      boot = boot! + const Duration(minutes: 4);
      now = now.add(const Duration(minutes: 4));
      send(service, _foreground);
      await pumpEventQueue();

      expect(service.isLocked.value, isFalse);
    });

    test('a boot clock unreadable on resume leaves the wall clock', () async {
      boot = const Duration(hours: 3);
      final service = await unlocked();

      send(service, _background);
      boot = null;
      now = now.add(const Duration(minutes: 4));
      send(service, _foreground);
      await pumpEventQueue();

      expect(service.isLocked.value, isFalse);
    });

    test('a boot clock that goes backwards locks', () async {
      boot = const Duration(hours: 3);
      final service = await unlocked();

      send(service, _background);
      boot = const Duration(hours: 1);
      send(service, _foreground);

      expect(service.isLocked.value, isTrue);
    });

    test('times from the first background state', () async {
      final service = await unlocked();

      service.handleLifecycle(AppLifecycleState.hidden);
      now = now.add(const Duration(minutes: 3));
      service.handleLifecycle(AppLifecycleState.paused);
      now = now.add(const Duration(minutes: 2));
      send(service, _foreground);

      expect(service.isLocked.value, isTrue);
    });

    test('inactive alone never starts the timer', () async {
      final service = await unlocked();

      service.handleLifecycle(AppLifecycleState.inactive);
      now = now.add(const Duration(hours: 1));
      service.handleLifecycle(AppLifecycleState.resumed);
      await pumpEventQueue();

      expect(service.isLocked.value, isFalse);
    });

    test('each resume starts a new absence', () async {
      final service = await unlocked();

      send(service, _background);
      now = now.add(const Duration(minutes: 4));
      send(service, _foreground);
      send(service, _background);
      now = now.add(const Duration(minutes: 4));
      send(service, _foreground);

      expect(service.isLocked.value, isFalse);
    });

    test('honours the stored timeout', () async {
      storage.values[SecureKey.appLockTimeoutSeconds] = '30';
      final service = await unlocked();

      send(service, _background);
      now = now.add(const Duration(seconds: 30));
      send(service, _foreground);

      expect(service.isLocked.value, isTrue);
    });

    test('a pause while locked starts no timer (the unlock prompt)', () async {
      final service = build();
      await service.init();
      expect(service.isLocked.value, isTrue);

      // The Android passcode screen pauses the app; the result can arrive
      // before the resume.
      send(service, _background);
      now = now.add(const Duration(minutes: 10));
      expect(await service.unlock(), BiometricResult.success);
      send(service, _foreground);

      expect(service.isLocked.value, isFalse);
    });

    test('detached changes nothing', () async {
      final service = await unlocked();

      service.handleLifecycle(AppLifecycleState.detached);
      now = now.add(const Duration(hours: 1));
      service.handleLifecycle(AppLifecycleState.resumed);

      expect(service.isLocked.value, isFalse);
    });
  });

  group('unlock', () {
    Future<DefaultAppLockService> locked() async {
      final service = build();
      await service.init();
      expect(service.isLocked.value, isTrue);
      return service;
    }

    test('does not prompt when not locked', () async {
      final service = await unlocked();

      expect(await service.unlock(), BiometricResult.success);
      expect(biometrics.reasons, isEmpty);
    });

    test('success and unavailable clear the lock', () async {
      for (final result in <BiometricResult>[
        BiometricResult.success,
        BiometricResult.unavailable,
      ]) {
        biometrics.results.add(result);
        final service = await locked();

        expect(await service.unlock(), result);
        expect(service.isLocked.value, isFalse, reason: '$result');
      }
      expect(biometrics.reasons, <BiometricReason>[
        BiometricReason.unlockApp,
        BiometricReason.unlockApp,
      ]);
    });

    test('cancelled, locked out and failed keep it locked', () async {
      final service = await locked();

      for (final result in <BiometricResult>[
        BiometricResult.cancelled,
        BiometricResult.lockedOut,
        BiometricResult.failed,
      ]) {
        biometrics.results.add(result);

        expect(await service.unlock(), result);
        expect(service.isLocked.value, isTrue, reason: '$result');
      }
    });

    test('a throwing prompt is failed and keeps it locked', () async {
      final service = build(biometricService: _ThrowingBiometrics());
      await service.init();

      expect(await service.unlock(), BiometricResult.failed);
      expect(service.isLocked.value, isTrue);
      expect(logger.messagesAt(LogLevel.warning), <String>[
        'app unlock failed: StateError',
      ]);
    });

    test('a second call while prompting shares the same prompt', () async {
      final gated = _GatedBiometrics();
      final service = build(biometricService: gated);
      await service.init();

      final first = service.unlock();
      final second = service.unlock();

      expect(identical(first, second), isTrue);
      expect(gated.reasons, hasLength(1));

      gated.gate.complete(BiometricResult.cancelled);
      expect(await first, BiometricResult.cancelled);
      expect(await second, BiometricResult.cancelled);

      // Done: the next call prompts again.
      gated.gate = Completer<BiometricResult>();
      final third = service.unlock();
      expect(gated.reasons, hasLength(2));
      gated.gate.complete(BiometricResult.success);
      expect(await third, BiometricResult.success);
      expect(service.isLocked.value, isFalse);
    });
  });

  group('session events', () {
    test('signed out and expired clear the lock', () async {
      for (final event in <SessionEvent>[
        SessionEvent.signedOut,
        SessionEvent.expired,
      ]) {
        final service = build();
        await service.init();
        expect(service.isLocked.value, isTrue);

        session.emit(event);
        await pumpEventQueue();

        expect(service.isLocked.value, isFalse, reason: '$event');
      }
    });

    test('signed in changes nothing', () async {
      final service = build();
      await service.init();

      session.emit(SessionEvent.signedIn);
      await pumpEventQueue();

      expect(service.isLocked.value, isTrue);
    });

    test('a new user does not inherit a disabled lock', () async {
      final service = await unlocked();
      await service.setEnabled(enabled: false);
      session.emit(SessionEvent.signedOut);
      await pumpEventQueue();
      expect(service.isEnabled, isTrue);
      expect(service.timeout, const Duration(minutes: 5));
    });

    test('a sign-out forgets the background time', () async {
      final service = await unlocked();

      send(service, _background);
      session.emit(SessionEvent.signedOut);
      await pumpEventQueue();
      // Signed in again while away.
      now = now.add(const Duration(minutes: 10));
      send(service, _foreground);

      expect(service.isLocked.value, isFalse);
    });

    test('init twice leaves one subscription, which dispose ends', () async {
      final service = build();
      await service.init();
      await service.init();

      service.dispose();

      expect(session.controller.hasListener, isFalse);
    });
  });

  group('setEnabled', () {
    test('false persists and unlocks; true persists', () async {
      final service = build();
      await service.init();

      await service.setEnabled(enabled: false);
      expect(storage.values[SecureKey.appLockEnabled], 'false');
      expect(service.isEnabled, isFalse);
      expect(service.isLocked.value, isFalse);

      await service.setEnabled(enabled: true);
      expect(storage.values[SecureKey.appLockEnabled], 'true');
      expect(service.isEnabled, isTrue);
      expect(service.isLocked.value, isFalse);
    });

    test('a failed write is logged and still applies for this run', () async {
      final service = build();
      await service.init();
      storage.failWrites = true;

      await service.setEnabled(enabled: false);

      expect(service.isEnabled, isFalse);
      expect(service.isLocked.value, isFalse);
      expect(logger.messagesAt(LogLevel.warning), <String>[
        'app lock setting not saved: UnknownException',
      ]);
    });
  });

  group('dispose', () {
    test('stops listening to session events', () async {
      final service = build();
      await service.init();

      service.dispose();
      await pumpEventQueue();
      session.emit(SessionEvent.signedOut);
      await pumpEventQueue();

      expect(service.isLocked.value, isTrue);
      expect(session.controller.hasListener, isFalse);
    });
  });

  group('lifecycle listener', () {
    testWidgets('system Back is handled only while locked', (tester) async {
      final service = build(listenToLifecycle: true);
      await service.init();
      expect(await tester.binding.handlePopRoute(), isTrue);
      await service.unlock();
      expect(await service.didPopRoute(), isFalse);
    });

    testWidgets('follows the real app lifecycle', (tester) async {
      final service = build(listenToLifecycle: true);
      session.isAuthenticated = false;
      await service.init();
      session.isAuthenticated = true;

      _background.forEach(tester.binding.handleAppLifecycleStateChanged);
      now = now.add(const Duration(minutes: 6));
      _foreground.forEach(tester.binding.handleAppLifecycleStateChanged);

      expect(service.isLocked.value, isTrue);
    });

    testWidgets('stops after dispose', (tester) async {
      final service = build(listenToLifecycle: true);
      session.isAuthenticated = false;
      await service.init();
      session.isAuthenticated = true;

      service.dispose();
      _background.forEach(tester.binding.handleAppLifecycleStateChanged);
      now = now.add(const Duration(minutes: 6));
      _foreground.forEach(tester.binding.handleAppLifecycleStateChanged);

      expect(service.isLocked.value, isFalse);
    });

    testWidgets('init twice leaves one listener, which dispose ends', (
      tester,
    ) async {
      final service = build(listenToLifecycle: true);
      session.isAuthenticated = false;
      await service.init();
      await service.init();
      session.isAuthenticated = true;

      // A listener left over from the first init would still lock.
      service.dispose();
      _background.forEach(tester.binding.handleAppLifecycleStateChanged);
      now = now.add(const Duration(minutes: 6));
      _foreground.forEach(tester.binding.handleAppLifecycleStateChanged);

      expect(service.isLocked.value, isFalse);
    });
  });
}

/// Storage whose reads throw, against its contract.
final class _ThrowingReadStorage extends FakeSecureStorageService {
  @override
  Future<String?> read(SecureKey key) async => throw StateError('keystore');
}

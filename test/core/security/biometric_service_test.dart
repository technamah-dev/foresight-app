import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/security/biometric_service.dart';
import 'package:foresight/core/utils/logger.dart';
import 'package:get/get.dart';
import 'package:local_auth/local_auth.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/recording_logger.dart';
import '../../helpers/translations.dart';

class _MockAuth extends Mock implements LocalAuthentication;

/// What each plugin code must become. Every code is listed, so a new code in a
/// plugin update fails this test until it is mapped on purpose.
const _expected = <LocalAuthExceptionCode, BiometricResult>{
  LocalAuthExceptionCode.authInProgress: BiometricResult.cancelled,
  LocalAuthExceptionCode.uiUnavailable: BiometricResult.cancelled,
  LocalAuthExceptionCode.userCanceled: BiometricResult.cancelled,
  LocalAuthExceptionCode.timeout: BiometricResult.cancelled,
  LocalAuthExceptionCode.systemCanceled: BiometricResult.cancelled,
  LocalAuthExceptionCode.noCredentialsSet: BiometricResult.unavailable,
  LocalAuthExceptionCode.noBiometricsEnrolled: BiometricResult.unavailable,
  LocalAuthExceptionCode.noBiometricHardware: BiometricResult.unavailable,
  LocalAuthExceptionCode.biometricHardwareTemporarilyUnavailable:
      BiometricResult.failed,
  LocalAuthExceptionCode.temporaryLockout: BiometricResult.lockedOut,
  LocalAuthExceptionCode.biometricLockout: BiometricResult.lockedOut,
  LocalAuthExceptionCode.userRequestedFallback: BiometricResult.failed,
  LocalAuthExceptionCode.deviceError: BiometricResult.failed,
  LocalAuthExceptionCode.unknownError: BiometricResult.failed,
};

void main() {
  late _MockAuth auth;
  late RecordingLogger logger;
  late LocalAuthBiometricService service;
  late Map<Symbol, Object?> lastArguments;

  void answerAuthenticate(Future<bool> Function() answer) {
    when(
      () => auth.authenticate(
        localizedReason: any(named: 'localizedReason'),
        biometricOnly: any(named: 'biometricOnly'),
        sensitiveTransaction: any(named: 'sensitiveTransaction'),
        persistAcrossBackgrounding: any(named: 'persistAcrossBackgrounding'),
      ),
    ).thenAnswer((invocation) {
      lastArguments = invocation.namedArguments;
      return answer();
    });
  }

  setUp(() {
    auth = _MockAuth();
    logger = RecordingLogger();
    lastArguments = const <Symbol, Object?>{};
    service = LocalAuthBiometricService(
      auth: auth,
      logger: logger,
      translate: (key) => 'translated $key',
    );
  });

  tearDown(Get.reset);

  group('isAvailable', () {
    test('passes through the device answer', () async {
      when(() => auth.isDeviceSupported()).thenAnswer((_) async => true);
      expect(await service.isAvailable(), isTrue);

      when(() => auth.isDeviceSupported()).thenAnswer((_) async => false);
      expect(await service.isAvailable(), isFalse);
    });

    test('availability is unknown when the plugin throws', () async {
      when(() => auth.isDeviceSupported())
          .thenThrow(PlatformException(code: 'no_activity'));

      expect(await service.isAvailable(), isNull);
      expect(logger.messagesAt(LogLevel.warning), <String>[
        'biometric availability failed: PlatformException',
      ]);
    });
  });

  group('authenticate', () {
    test('true is success, false is cancelled', () async {
      answerAuthenticate(() async => true);
      expect(
        await service.authenticate(BiometricReason.unlockApp),
        BiometricResult.success,
      );

      answerAuthenticate(() async => false);
      expect(
        await service.authenticate(BiometricReason.unlockApp),
        BiometricResult.cancelled,
      );
    });

    test('asks with the translated reason and allows the passcode', () async {
      answerAuthenticate(() async => true);

      await service.authenticate(BiometricReason.sensitiveAction);

      expect(
        lastArguments[#localizedReason],
        'translated biometric.reason.sensitive_action',
      );
      expect(lastArguments[#biometricOnly], isFalse);
      expect(lastArguments[#persistAcrossBackgrounding], isTrue);
    });

    test('maps every plugin error code', () async {
      expect(
        _expected.keys.toSet(),
        LocalAuthExceptionCode.values.toSet(),
        reason: 'a new plugin code must be mapped on purpose',
      );
      for (final MapEntry(key: code, value: result) in _expected.entries) {
        answerAuthenticate(
          () async => throw LocalAuthException(
            code: code,
            description: 'details with no secrets',
          ),
        );

        expect(
          await service.authenticate(BiometricReason.unlockApp),
          result,
          reason: code.name,
        );
      }
      expect(logger.messagesAt(LogLevel.info), <String>[
        for (final code in _expected.keys)
          'biometric prompt ended: ${code.name}',
      ]);
    });

    test('any other error is failed', () async {
      answerAuthenticate(() async => throw StateError('activity gone'));

      expect(
        await service.authenticate(BiometricReason.unlockApp),
        BiometricResult.failed,
      );
      expect(logger.messagesAt(LogLevel.warning), <String>[
        'biometric prompt failed: StateError',
      ]);
    });
  });

  group('defaults', () {
    test('translates the reason with GetX', () async {
      useAppTranslations();
      final translated = LocalAuthBiometricService(auth: auth);
      answerAuthenticate(() async => true);

      await translated.authenticate(BiometricReason.unlockApp);

      expect(lastArguments[#localizedReason], 'Unlock Foresight');
    });

    test('builds its own LocalAuthentication', () {
      expect(LocalAuthBiometricService(), isA<BiometricService>());
    });

    test('every reason has a translation', () {
      useAppTranslations();
      for (final reason in BiometricReason.values) {
        expect(reason.messageKey.tr, isNot(reason.messageKey));
      }
    });
  });
}

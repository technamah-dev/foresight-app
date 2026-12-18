import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/errors/app_exception.dart';
import 'package:foresight/core/security/secure_storage_service.dart';
import 'package:foresight/core/utils/logger.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/recording_logger.dart';

final class _MockStorage extends Mock implements FlutterSecureStorage;

void main() {
  late _MockStorage storage;
  late RecordingLogger logger;
  late FlutterSecureStorageService service;

  setUp(() {
    storage = _MockStorage();
    logger = RecordingLogger();
    service = FlutterSecureStorageService(storage: storage, logger: logger);
  });

  group('SecureKey', () {
    test('storage keys are fixed and distinct', () {
      expect(
        {for (final key in SecureKey.values) key: key.storageKey},
        <SecureKey, String>{
          SecureKey.accessToken: 'auth.access_token',
          SecureKey.refreshToken: 'auth.refresh_token',
          SecureKey.accessTokenExpiresAt: 'auth.access_token_expires_at',
          SecureKey.appLockEnabled: 'settings.app_lock_enabled',
          SecureKey.appLockTimeoutSeconds: 'settings.app_lock_timeout_seconds',
          SecureKey.themeChoice: 'settings.theme_choice',
        },
      );
    });
  });

  group('FlutterSecureStorageService', () {
    test('the default store keeps iOS items on this device, after the first '
        'unlock', () {
      expect(
        FlutterSecureStorageService.defaultStorage.iOptions.accessibility,
        KeychainAccessibility.first_unlock_this_device,
      );
    });

    test('read uses the storage key', () async {
      when(() => storage.read(key: 'auth.refresh_token'))
          .thenAnswer((_) async => 'refresh-1');

      expect(await service.read(SecureKey.refreshToken), 'refresh-1');
    });

    test('a failing read returns null and logs no value', () async {
      when(() => storage.read(key: any(named: 'key')))
          .thenThrow(PlatformException(code: 'boom', message: 'secret-value'));

      expect(await service.read(SecureKey.accessToken), isNull);
      expect(logger.messagesAt(LogLevel.warning), <String>[
        'secure storage read failed (PlatformException) for accessToken',
      ]);
      expect(logger.lines.join(), isNot(contains('secret-value')));
    });

    test('write uses the storage key', () async {
      when(
        () => storage.write(
          key: any(named: 'key'),
          value: any(named: 'value'),
        ),
      ).thenAnswer((_) async {});

      await service.write(SecureKey.appLockEnabled, 'false');

      verify(
        () => storage.write(key: 'settings.app_lock_enabled', value: 'false'),
      ).called(1);
    });

    test('a failing write throws UnknownException without the value', () async {
      when(
        () => storage.write(
          key: any(named: 'key'),
          value: any(named: 'value'),
        ),
      ).thenThrow(PlatformException(code: 'boom'));

      await expectLater(
        service.write(SecureKey.accessToken, 'access-1'),
        throwsA(isA<UnknownException>()),
      );
      expect(logger.lines.join(), isNot(contains('access-1')));
    });

    test('delete uses the storage key', () async {
      when(() => storage.delete(key: any(named: 'key')))
          .thenAnswer((_) async {});

      await service.delete(SecureKey.accessTokenExpiresAt);

      verify(() => storage.delete(key: 'auth.access_token_expires_at'))
          .called(1);
    });

    test('a failing delete throws UnknownException', () async {
      when(() => storage.delete(key: any(named: 'key')))
          .thenThrow(PlatformException(code: 'boom'));

      await expectLater(
        service.delete(SecureKey.accessToken),
        throwsA(isA<UnknownException>()),
      );
    });

    test('wipe deletes every key but device preferences, even after a '
        'failure', () async {
      when(() => storage.delete(key: any(named: 'key')))
          .thenAnswer((_) async {});
      when(() => storage.delete(key: 'auth.access_token'))
          .thenThrow(PlatformException(code: 'boom'));

      await service.wipe();

      for (final key in SecureKey.values) {
        if (key.keptOnSignOut) {
          verifyNever(() => storage.delete(key: key.storageKey));
        } else {
          verify(() => storage.delete(key: key.storageKey)).called(1);
        }
      }
      expect(SecureKey.values.where((key) => key.keptOnSignOut), <SecureKey>[
        SecureKey.themeChoice,
      ]);
      expect(logger.messagesAt(LogLevel.warning), hasLength(1));
    });

    test('works against the plugin test store', () async {
      FlutterSecureStorage.setMockInitialValues(<String, String>{});
      final real = FlutterSecureStorageService();

      await real.write(SecureKey.refreshToken, 'refresh-1');
      expect(await real.read(SecureKey.refreshToken), 'refresh-1');
      await real.wipe();
      expect(await real.read(SecureKey.refreshToken), isNull);
    });
  });
}

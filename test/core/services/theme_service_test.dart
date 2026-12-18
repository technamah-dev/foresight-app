import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/security/secure_storage_service.dart';
import 'package:foresight/core/services/theme_service.dart';
import 'package:foresight/core/utils/logger.dart';

import '../../helpers/fake_secure_storage_service.dart';
import '../../helpers/recording_logger.dart';

void main() {
  late FakeSecureStorageService storage;
  late RecordingLogger logger;
  late StoredThemeService service;

  setUp(() {
    storage = FakeSecureStorageService();
    logger = RecordingLogger();
    service = StoredThemeService(storage: storage, logger: logger);
  });

  test('with nothing saved, the app follows the phone', () async {
    await service.init();

    expect(service.choice.value, ThemeChoice.system);
  });

  test('reads the saved choice', () async {
    for (final choice in ThemeChoice.values) {
      storage.values[SecureKey.themeChoice] = choice.storageValue;
      await service.init();
      expect(service.choice.value, choice);
    }
  });

  test('an unknown saved value means follow the phone', () async {
    storage.values[SecureKey.themeChoice] = 'sepia';
    await service.init();

    expect(service.choice.value, ThemeChoice.system);
  });

  test('a choice applies at once and is saved', () async {
    await service.set(ThemeChoice.dark);

    expect(service.choice.value, ThemeChoice.dark);
    expect(storage.values[SecureKey.themeChoice], 'dark');

    final restarted = StoredThemeService(storage: storage);
    await restarted.init();
    expect(restarted.choice.value, ThemeChoice.dark);
  });

  test('a failed save still applies the choice, and is logged', () async {
    storage.failWrites = true;

    await service.set(ThemeChoice.light);

    expect(service.choice.value, ThemeChoice.light);
    expect(logger.messagesAt(LogLevel.warning), hasLength(1));
  });

  test('signing out keeps the choice', () async {
    await service.set(ThemeChoice.dark);
    storage.values[SecureKey.accessToken] = 'token';

    await storage.wipe();

    expect(storage.values, <SecureKey, String>{SecureKey.themeChoice: 'dark'});
  });
}

import 'package:foresight/core/errors/app_exception.dart';
import 'package:foresight/core/security/secure_storage_service.dart';
import 'package:foresight/core/utils/logger.dart';
import 'package:get/get.dart';

/// The theme the user picked in Profile (Sprint 24 spec T1).
enum ThemeChoice {
  /// Follows the phone's dark-mode setting: the default.
  system('system'),
  light('light'),
  dark('dark');

  ThemeChoice(this.storageValue);

  final String storageValue;

  /// Missing or unknown values mean [system].
  static ThemeChoice fromStorage(String? value) => ThemeChoice.values
      .firstWhere((c) => c.storageValue == value, orElse: () => system);
}

/// Holds the theme choice, saved on the device. `ForesightApp` watches
/// [choice], so a change applies at once on every screen.
abstract interface class ThemeService {
  Rx<ThemeChoice> get choice;

  /// Reads the saved choice. Call once before the first frame. Never throws.
  Future<void> init();

  /// Applies [value] at once and saves it. A failed save is logged and the
  /// choice still applies for this session. Never throws.
  Future<void> set(ThemeChoice value);
}

final class StoredThemeService implements ThemeService {
  StoredThemeService({
    required this._storage,
    this._logger = const SilentLogger(),
  });

  final SecureStorageService _storage;
  final AppLogger _logger;

  @override
  final Rx<ThemeChoice> choice = ThemeChoice.system.obs;

  @override
  Future<void> init() async {
    choice.value = ThemeChoice.fromStorage(
      await _storage.read(SecureKey.themeChoice),
    );
  }

  @override
  Future<void> set(ThemeChoice value) async {
    choice.value = value;
    try {
      await _storage.write(SecureKey.themeChoice, value.storageValue);
    } on UnknownException {
      _logger.warning('theme choice not saved; it applies until restart');
    }
  }
}

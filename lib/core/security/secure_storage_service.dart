import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:foresight/core/errors/app_exception.dart';
import 'package:foresight/core/utils/logger.dart';

/// Every value the app keeps in secure storage. Nothing else may be stored
/// there, and tokens may be stored nowhere else.
enum SecureKey {
  accessToken('auth.access_token'),
  refreshToken('auth.refresh_token'),

  /// ISO-8601 UTC timestamp.
  accessTokenExpiresAt('auth.access_token_expires_at'),

  /// 'true' or 'false'. Missing means enabled.
  appLockEnabled('settings.app_lock_enabled'),

  /// Whole seconds. Missing means the default (5 minutes).
  appLockTimeoutSeconds('settings.app_lock_timeout_seconds'),

  /// 'system', 'light' or 'dark'. Missing means 'system'. A device
  /// preference, so signing out keeps it (Sprint 24 spec T1-3).
  themeChoice('settings.theme_choice', keptOnSignOut: true);

  SecureKey(this.storageKey, {this.keptOnSignOut = false});

  final String storageKey;

  /// Left in place by `SecureStorageService.wipe`.
  final bool keptOnSignOut;
}

/// Keychain (iOS, `first_unlock_this_device`) and Keystore-backed (Android)
/// storage.
abstract interface class SecureStorageService {
  /// Null when missing or unreadable. Never throws.
  Future<String?> read(SecureKey key);

  /// Throws `UnknownException` when the platform store fails.
  Future<void> write(SecureKey key, String value);

  /// Throws `UnknownException` when the platform store fails.
  Future<void> delete(SecureKey key);

  /// Deletes every [SecureKey] except device preferences
  /// ([SecureKey.keptOnSignOut]). Used on sign-out and account deletion.
  /// Never throws; failures are logged.
  Future<void> wipe();
}

/// [SecureStorageService] over `flutter_secure_storage`. Values are never
/// logged; failures are logged with the key name and the error type only.
final class FlutterSecureStorageService implements SecureStorageService {
  FlutterSecureStorageService({
    FlutterSecureStorage? storage,
    this._logger = const SilentLogger(),
  }) : _storage = storage ?? defaultStorage;

  /// iOS: KeychainAccessibility.first_unlock_this_device. Android: the v11
  /// defaults (Keystore-backed). Exposed so a test can assert it.
  static const FlutterSecureStorage defaultStorage = FlutterSecureStorage(
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
  );

  final FlutterSecureStorage _storage;
  final AppLogger _logger;

  @override
  Future<String?> read(SecureKey key) async {
    try {
      return await _storage.read(key: key.storageKey);
    } on Object catch (error) {
      _logger.warning(_failure('read', key, error));
      return null;
    }
  }

  @override
  Future<void> write(SecureKey key, String value) async {
    try {
      await _storage.write(key: key.storageKey, value: value);
    } on Object catch (error) {
      _logger.warning(_failure('write', key, error));
      throw const UnknownException();
    }
  }

  @override
  Future<void> delete(SecureKey key) async {
    try {
      await _storage.delete(key: key.storageKey);
    } on Object catch (error) {
      _logger.warning(_failure('delete', key, error));
      throw const UnknownException();
    }
  }

  @override
  Future<void> wipe() async {
    // One key at a time, so a failure cannot leave the others behind.
    for (final key in SecureKey.values) {
      if (key.keptOnSignOut) continue;
      try {
        await delete(key);
      } on UnknownException {
        // Already logged by delete; carry on with the next key.
      }
    }
  }

  // "failed (Type) for key": a `key: value` shape would be masked by the
  // redactor and lose the error type.
  static String _failure(String operation, SecureKey key, Object error) =>
      'secure storage $operation failed (${error.runtimeType}) for ${key.name}';
}

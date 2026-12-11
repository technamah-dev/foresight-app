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
  appLockTimeoutSeconds('settings.app_lock_timeout_seconds');

  SecureKey(this.storageKey);

  final String storageKey;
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

  /// Deletes every [SecureKey]. Used on sign-out and account deletion.
  /// Never throws; failures are logged.
  Future<void> wipe();
}

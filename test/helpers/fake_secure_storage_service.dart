import 'package:foresight/core/errors/app_exception.dart';
import 'package:foresight/core/security/secure_storage_service.dart';

/// In-memory secure storage. Flip [failWrites] or [failDeletes] to make those
/// calls throw `UnknownException`, as the real service does when the
/// platform store fails.
class FakeSecureStorageService implements SecureStorageService {
  FakeSecureStorageService([Map<SecureKey, String>? values])
    : values = <SecureKey, String>{...?values};

  final Map<SecureKey, String> values;

  bool failWrites = false;
  bool failDeletes = false;

  int wipeCalls = 0;
  final List<SecureKey> deleted = <SecureKey>[];

  @override
  Future<String?> read(SecureKey key) async => values[key];

  @override
  Future<void> write(SecureKey key, String value) async {
    if (failWrites) throw const UnknownException();
    values[key] = value;
  }

  @override
  Future<void> delete(SecureKey key) async {
    if (failDeletes) throw const UnknownException();
    deleted.add(key);
    values.remove(key);
  }

  @override
  Future<void> wipe() async {
    wipeCalls++;
    values.clear();
  }
}

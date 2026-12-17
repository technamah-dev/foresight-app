import 'package:uuid/uuid.dart';

/// Idempotency keys for state-changing intents such as a practice order
/// (build prompt §6). One key per intent: a retry of the same intent reuses
/// it, so the server answers it once; a new intent gets a new key. The keys
/// are never logged (the redactor masks every UUID).
class IdempotencyKeys {
  const IdempotencyKeys([this._uuid = const Uuid()]);

  final Uuid _uuid;

  static final RegExp _v4 = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
  );

  /// A fresh UUID v4.
  String next() => _uuid.v4();

  /// A lower-case UUID v4, as [next] makes them.
  static bool isValid(String key) => _v4.hasMatch(key);
}

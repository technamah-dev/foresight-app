import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/utils/idempotency.dart';

void main() {
  test('each key is a fresh UUID v4', () {
    const keys = IdempotencyKeys();
    final made = <String>{for (var i = 0; i < 50; i++) keys.next()};

    expect(made, hasLength(50));
    expect(made.every(IdempotencyKeys.isValid), isTrue);
  });

  test('only a lower-case UUID v4 is valid', () {
    expect(
      IdempotencyKeys.isValid('3f2b8c1e-9d4a-4b7e-8a1c-2e5f6a7b8c9d'),
      isTrue,
    );
    for (final key in <String>[
      '',
      'not-a-key',
      '3F2B8C1E-9D4A-4B7E-8A1C-2E5F6A7B8C9D',
      // Version 1, and a bad variant.
      '3f2b8c1e-9d4a-1b7e-8a1c-2e5f6a7b8c9d',
      '3f2b8c1e-9d4a-4b7e-ca1c-2e5f6a7b8c9d',
      ' 3f2b8c1e-9d4a-4b7e-8a1c-2e5f6a7b8c9d',
      '3f2b8c1e9d4a4b7e8a1c2e5f6a7b8c9d',
    ]) {
      expect(IdempotencyKeys.isValid(key), isFalse, reason: key);
    }
  });
}

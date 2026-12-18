import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/translations/en_us.dart';

/// String literals in `lib/` shaped like a translation key: lower_snake_case
/// words joined by dots, such as `'otp.resend'`.
final RegExp _keyLiteral = RegExp(r"'([a-z][a-z_]*(?:\.[a-z][a-z_]*)+)'");

/// Key-shaped literals that are not translation keys: bundle ids, request
/// option keys and secure-storage keys.
const Set<String> _notKeys = <String>{
  'com.technamah.foresight',
  'com.technamah.foresight.dev',
  'com.technamah.foresight.staging',
  'foresight.auth_retried',
  'foresight.retry_attempt',
  'foresight.skip_auth',
  'foresight.log_started_at',
  'auth.access_token',
  'auth.access_token_expires_at',
  'auth.refresh_token',
  'settings.app_lock_enabled',
  'settings.app_lock_timeout_seconds',
  'settings.theme_choice',
};

void main() {
  test('every translation key the code names exists in English', () {
    final missing = <String>[];
    final files = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'))
        // The table itself.
        .where((file) => !file.path.endsWith('en_us.dart'));
    for (final file in files) {
      for (final match in _keyLiteral.allMatches(file.readAsStringSync())) {
        final key = match.group(1)!;
        if (!_notKeys.contains(key) && !enUs.containsKey(key)) {
          missing.add('${file.path}: $key');
        }
      }
    }

    expect(missing, isEmpty);
  });
}

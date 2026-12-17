/// Masks tokens, OTPs, emails, phone numbers, ids and location in text and in
/// decoded JSON before anything is logged.
///
/// It errs on the side of masking too much: a log line that loses a harmless
/// number is fine, a log line that leaks a token is not.
final class Redactor {
  const Redactor();

  static const mask = '[REDACTED]';

  /// Phone-like numbers: 9 to 15 digits, optionally led by `+`, separated by
  /// single spaces, dashes or brackets. ISO dates (8 digits) and times survive.
  static final RegExp phonePattern = RegExp(
    r'(?<!\d)\+?\(?\d(?:[\s()-]{0,2}\d){8,14}(?![\d:])',
  );

  /// Keys whose values are always masked, compared after lower-casing and
  /// removing `_` and `-`.
  static const Set<String> sensitiveKeys = <String>{
    'token',
    'accesstoken',
    'refreshtoken',
    'idtoken',
    'apptoken',
    'appchecktoken',
    'xfirebaseappcheck',
    'pushtoken',
    'devicetoken',
    'authorization',
    'password',
    'secret',
    'otp',
    'code',
    'idempotencykey',
    'email',
    'phone',
    'phonenumber',
    'dateofbirth',
    'dob',
    'lat',
    'lng',
    'lon',
    'latitude',
    'longitude',
    'location',
    'address',
    'displayname',
    'firstname',
    'lastname',
    'fullname',
    'name',
    'id',
    'userid',
  };

  /// Whether [key] names a sensitive value. Besides [sensitiveKeys], any key
  /// ending in `token`, `secret` or `password` counts.
  static bool isSensitiveKey(String key) {
    final normalized = key.toLowerCase().replaceAll(RegExp('[_-]'), '');
    return sensitiveKeys.contains(normalized) ||
        normalized.endsWith('token') ||
        normalized.endsWith('secret') ||
        normalized.endsWith('password');
  }

  static final RegExp _bearer = RegExp(r'(bearer)\s+\S+', caseSensitive: false);

  static final RegExp _jwt = RegExp(
    r'eyJ[\w-]+\.[\w-]+\.[\w-]+',
    caseSensitive: false,
  );

  // "key": "value", 'key': 'value', "key": 123, "key": {flat object},
  // "key": [flat array]. Deeper objects are left to the pairs inside them.
  static final RegExp _quotedKeyValue = RegExp(
    r'''(["'])([A-Za-z][\w-]*)\1(\s*:\s*)("(?:[^"\\]|\\.)*"|'(?:[^'\\]|\\.)*'|\{[^{}]*\}|\[[^\[\]]*\]|[^,{}\[\]\s]+)''',
  );

  // key=value, including inside query strings.
  static final RegExp _equalsKeyValue = RegExp(
    r'''(?<![\w-])([A-Za-z][\w-]*)(\s*=\s*)[^&\s,;"']*''',
  );

  // key: value, up to the next delimiter (spaces belong to the value, so a
  // display name with a space is masked whole).
  static final RegExp _colonKeyValue = RegExp(
    r'''(?<![\w-])([A-Za-z][\w-]*)(\s*:\s*)(?:"(?:[^"\\]|\\.)*"|'(?:[^'\\]|\\.)*'|[^,;&}\n"']*)''',
  );

  static final RegExp _email = RegExp(
    r'[\w.+-]+@[\w-]+(?:\.[\w-]+)+',
    caseSensitive: false,
  );

  static final RegExp _uuid = RegExp(
    r'\b[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\b',
    caseSensitive: false,
  );

  static final RegExp _ourIds = RegExp(
    r'\b(?:usr|ord|act)_\w+',
    caseSensitive: false,
  );

  /// Redacts free text.
  String redact(String input) {
    if (input.isEmpty) return input;
    var out = input.replaceAllMapped(_bearer, (m) => '${m[1]} $mask');
    out = out.replaceAll(_jwt, mask);
    out = _maskQuotedPairs(out);
    out = out.replaceAllMapped(_equalsKeyValue, (m) {
      if (!isSensitiveKey(m[1]!)) return m[0]!;
      return '${m[1]}${m[2]}$mask';
    });
    out = out.replaceAllMapped(_colonKeyValue, (m) {
      if (!isSensitiveKey(m[1]!)) return m[0]!;
      return '${m[1]}${m[2]}$mask';
    });
    out = out.replaceAll(_email, mask);
    out = out.replaceAll(_uuid, mask);
    out = out.replaceAll(_ourIds, mask);
    return out.replaceAll(phonePattern, mask);
  }

  static String _maskQuotedPairs(String text) =>
      text.replaceAllMapped(_quotedKeyValue, (m) {
        final pair = '${m[1]}${m[2]}${m[1]}${m[3]}';
        if (isSensitiveKey(m[2]!)) return '$pair"$mask"';
        final value = m[4]!;
        // A flat object or array may hold sensitive pairs of its own.
        final nested = value.startsWith('{') || value.startsWith('[');
        return nested ? '$pair${_maskQuotedPairs(value)}' : m[0]!;
      });

  /// Deep copy of decoded JSON with sensitive keys masked and every string
  /// passed through [redact].
  Object? redactJson(Object? value) => switch (value) {
    final Map<Object?, Object?> map => <String, Object?>{
      for (final MapEntry(:key, :value) in map.entries)
        redact('$key'): isSensitiveKey('$key') ? mask : redactJson(value),
    },
    final List<Object?> list => <Object?>[
      for (final item in list) redactJson(item),
    ],
    final String text => redact(text),
    final num number => redact('$number') == '$number' ? number : mask,
    _ => value,
  };
}

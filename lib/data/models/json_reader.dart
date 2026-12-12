/// Typed reads from decoded JSON. A missing field or a wrong type is a
/// [FormatException] that names the field, never a cast error. Messages hold
/// field names only, never values.
extension type const JsonReader(Map<String, Object?> _json) {
  /// [json] must be an object; [what] names it in the error.
  static JsonReader of(Object? json, String what) => switch (json) {
    final Map<String, Object?> map => JsonReader(map),
    _ => throw FormatException('$what is not an object'),
  };

  T required<T extends Object>(String key) => switch (_json[key]) {
    final T value => value,
    _ => throw FormatException('$key is missing or has the wrong type'),
  };

  T? optional<T extends Object>(String key) => switch (_json[key]) {
    null => null,
    final T value => value,
    _ => throw FormatException('$key has the wrong type'),
  };

  /// The raw value, for a nested model's own `fromJson`.
  Object? operator [](String key) => _json[key];

  JsonReader object(String key) => of(_json[key], key);

  DateTime? optionalTimestamp(String key) {
    final raw = optional<String>(key);
    if (raw == null) return null;
    return DateTime.tryParse(raw)?.toUtc() ??
        (throw FormatException('$key is not a timestamp'));
  }

  DateTime requiredTimestamp(String key) =>
      optionalTimestamp(key) ??
      (throw FormatException('$key is missing or has the wrong type'));

  /// Epoch seconds, as the BFF sends candle and tick times, from 1970 to the
  /// end of what DateTime holds; anything else is malformed.
  DateTime? optionalEpochSeconds(String key) {
    final seconds = optional<int>(key);
    if (seconds == null) return null;
    if (seconds < 0 || seconds > _maxEpochSeconds) {
      throw FormatException('$key is not a time');
    }
    return DateTime.fromMillisecondsSinceEpoch(seconds * 1000, isUtc: true);
  }

  DateTime requiredEpochSeconds(String key) =>
      optionalEpochSeconds(key) ??
      (throw FormatException('$key is missing or has the wrong type'));

  /// DateTime's limit: 100,000,000 days after 1970.
  static const _maxEpochSeconds = 8640000000000;

  /// A list whose items [parse] reads, each with its own errors.
  List<T> list<T>(String key, T Function(Object? item) parse) =>
      switch (_json[key]) {
        final List<Object?> items => List<T>.unmodifiable(items.map(parse)),
        _ => throw FormatException('$key is not a list'),
      };

  List<String> strings(String key) => switch (_json[key]) {
    null => const <String>[],
    final List<Object?> list when list.every((item) => item is String) =>
      List<String>.unmodifiable(list.cast<String>()),
    _ => throw FormatException('$key is not a list of strings'),
  };
}

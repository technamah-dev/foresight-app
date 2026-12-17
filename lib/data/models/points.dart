/// Practice points from the practice API. They arrive as decimal strings with
/// at most two places ("10000.00", "-1.50"). Doubles would round them, so they
/// are kept as whole hundredths. Points have no cash value.
library;

/// Hundredths in one point.
const int _scale = 100;

/// An optional minus sign (profit and loss can be negative), at most 15 whole
/// digits, so hundredths fit in 64 bits, and at most two decimal places. No
/// plus sign and no exponent.
final RegExp _decimal = RegExp(r'^(-)?(\d{1,15})(?:\.(\d{1,2}))?$');

/// An amount of practice points, held exactly as hundredths: 42.50 is 4250.
extension type const Points._(int hundredths) implements Object {
  /// [hundredths] may be negative, for a loss.
  factory Points(int hundredths) => Points._(hundredths);

  /// [points] whole points.
  factory Points.whole(int points) => Points._(points * _scale);

  /// Parses a string such as "25", "25.5" or "-1.00". A [FormatException]
  /// names [field], never the value.
  factory Points.parse(String raw, String field) {
    final match = _decimal.firstMatch(raw);
    if (match == null) throw FormatException('$field is not a points amount');
    final whole = int.parse(match[2]!);
    final fraction = int.parse((match[3] ?? '').padRight(2, '0'));
    final value = whole * _scale + fraction;
    return Points._(match[1] == null ? value : -value);
  }

  static const Points zero = Points._(0);

  /// A nullable JSON field: absent or null is null; anything but a points
  /// string is a [FormatException].
  static Points? fromJson(Object? json, String field) => switch (json) {
    null => null,
    final String raw => Points.parse(raw, field),
    _ => throw FormatException('$field has the wrong type'),
  };

  /// Whole points, rounded toward zero: 42.99 is 42 and -1.50 is -1.
  int get wholePoints => hundredths ~/ _scale;

  bool get isNegative => hundredths < 0;

  /// The API's form: two decimal places, a minus sign for a loss ("25.00",
  /// "-1.50").
  String toJson() {
    final magnitude = hundredths.abs();
    final fraction = (magnitude % _scale).toString().padLeft(2, '0');
    return '${hundredths < 0 ? '-' : ''}${magnitude ~/ _scale}.$fraction';
  }

  Points operator +(Points other) => Points._(hundredths + other.hundredths);
  Points operator -(Points other) => Points._(hundredths - other.hundredths);
  Points operator -() => Points._(-hundredths);
  bool operator <(Points other) => hundredths < other.hundredths;
  bool operator <=(Points other) => hundredths <= other.hundredths;
  bool operator >(Points other) => hundredths > other.hundredths;
  bool operator >=(Points other) => hundredths >= other.hundredths;
}

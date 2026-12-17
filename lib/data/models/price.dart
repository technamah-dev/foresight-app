/// Exact amounts from the market API. Kalshi's dollar and fixed-point fields
/// arrive as strings ("0.4100", "18250.00"). Doubles would round them, so
/// they are kept as whole ten-thousandths.
library;

/// Ten-thousandths in one unit.
const int _scale = 10000;

/// At most 14 whole digits, so ten-thousandths fit in 64 bits; at most four
/// decimal places; no sign and no exponent.
final RegExp _decimal = RegExp(r'^(\d{1,14})(?:\.(\d{1,4}))?$');

int _tenThousandths(String raw, String field) {
  final match = _decimal.firstMatch(raw);
  if (match == null) throw FormatException('$field is not a decimal');
  final whole = int.parse(match[1]!);
  final fraction = int.parse((match[2] ?? '').padRight(4, '0'));
  return whole * _scale + fraction;
}

/// What one Yes or No contract costs, from 0 to 1. A contract pays 1 if it
/// resolves its way and 0 if not, so the price is also the market's chance.
/// Held exactly as ten-thousandths: 0.41 is 4100.
extension type const Price._(int tenThousandths) implements Object {
  /// [tenThousandths] must be within 0 and 10000.
  factory Price(int tenThousandths) =>
      Price._(RangeError.checkValueInInterval(tenThousandths, 0, _scale));

  /// Parses a dollar string such as "0.41" or "0.4100". A [FormatException]
  /// names [field], never the value.
  factory Price.parse(String raw, String field) {
    final value = _tenThousandths(raw, field);
    if (value > _scale) throw FormatException('$field is above 1');
    return Price._(value);
  }

  /// Halfway between [a] and [b], rounded down to a ten-thousandth.
  factory Price.midpoint(Price a, Price b) =>
      Price._((a.tenThousandths + b.tenThousandths) ~/ 2);

  static const Price zero = Price._(0);
  static const Price one = Price._(_scale);

  /// A nullable JSON field: absent or null is null; anything but a price
  /// string is a [FormatException].
  static Price? fromJson(Object? json, String field) => switch (json) {
    null => null,
    final String raw => Price.parse(raw, field),
    _ => throw FormatException('$field has the wrong type'),
  };

  /// The API's decimal string, with four places: 0.6 is "0.6000".
  String toJson() {
    final fraction = (tenThousandths % _scale).toString().padLeft(4, '0');
    return '${tenThousandths ~/ _scale}.$fraction';
  }

  /// 1 − this: the other side of the same contract. The No ask mirrors the
  /// Yes bid, because the order book holds bids only.
  Price get complement => Price._(_scale - tenThousandths);

  /// Whole percent, rounded half up: 0.4150 is 42.
  int get percent => (tenThousandths + 50) ~/ 100;

  /// A fraction of 1, for drawing only: never compute amounts with it.
  double get fraction => tenThousandths / _scale;

  bool operator <(Price other) => tenThousandths < other.tenThousandths;

  bool operator <=(Price other) => tenThousandths <= other.tenThousandths;

  bool operator >(Price other) => tenThousandths > other.tenThousandths;

  bool operator >=(Price other) => tenThousandths >= other.tenThousandths;
}

/// A count of contracts, such as volume or open interest. Kalshi sends these
/// as fixed-point strings ("18250.00"); held exactly as ten-thousandths.
extension type const Quantity._(int tenThousandths) implements Object {
  /// Parses a fixed-point string such as "18250.00".
  factory Quantity.parse(String raw, String field) =>
      Quantity._(_tenThousandths(raw, field));

  /// A whole number of contracts.
  factory Quantity.whole(int contracts) =>
      Quantity._(RangeError.checkNotNegative(contracts) * _scale);

  /// A nullable JSON field, like [Price.fromJson].
  static Quantity? fromJson(Object? json, String field) => switch (json) {
    null => null,
    final String raw => Quantity.parse(raw, field),
    _ => throw FormatException('$field has the wrong type'),
  };

  /// Whole contracts, rounded down.
  int get whole => tenThousandths ~/ _scale;
}

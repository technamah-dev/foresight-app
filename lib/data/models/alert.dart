/// Alerts (Sprint 5 spec §3): what the server watches for the user and
/// pushes about. The server decides when an alert fires; these models only
/// read what it returns and build what the contract accepts. Parsing is
/// strict: a missing field, a wrong type or an unknown value is a
/// [FormatException] that names the field, never the value.
library;

import 'package:foresight/core/utils/validators.dart';
import 'package:foresight/data/models/json_reader.dart';
import 'package:foresight/data/models/price.dart';

/// What an alert watches. [priceAbove] and [priceBelow] are custom alerts:
/// they carry a Yes price and are Pro only.
enum AlertType {
  priceMove('price_move'),
  result('result'),
  closingSoon('closing_soon'),
  priceAbove('price_above'),
  priceBelow('price_below');

  AlertType(this.wire);

  /// The value the API uses.
  final String wire;

  /// The free alerts, one switch each on a market.
  static const List<AlertType> standard = <AlertType>[
    priceMove,
    result,
    closingSoon,
  ];

  bool get isCustom => this == priceAbove || this == priceBelow;

  static AlertType fromJson(Object? json) => values.firstWhere(
    (type) => type.wire == json,
    orElse: () => throw const FormatException('type is not an alert type'),
  );
}

/// A custom alert's Yes price: above 0 and below 1.
bool _isThreshold(Price price) => price > Price.zero && price < Price.one;

/// One alert, from `GET /alerts` or `POST /alerts`.
final class Alert {
  const Alert({
    required this.id,
    required this.ticker,
    required this.type,
    required this.createdAt,
    this.threshold,
  });

  factory Alert.fromJson(Object? json) {
    final reader = JsonReader.of(json, 'alert');
    final id = reader.required<String>('id');
    if (!isId(id)) throw const FormatException('id is not an alert id');
    final ticker = reader.required<String>('ticker');
    if (!Validators.isMarketTicker(ticker)) {
      throw const FormatException('ticker is not a market ticker');
    }
    final type = AlertType.fromJson(reader['type']);
    final threshold = Price.fromJson(reader['threshold'], 'threshold');
    if (type.isCustom != (threshold != null)) {
      throw const FormatException('threshold does not match type');
    }
    if (threshold != null && !_isThreshold(threshold)) {
      throw const FormatException('threshold is out of range');
    }
    return Alert(
      id: id,
      ticker: ticker,
      type: type,
      threshold: threshold,
      createdAt: reader.requiredTimestamp('createdAt'),
    );
  }

  /// `GET /alerts`: `{items: [...]}`.
  static List<Alert> listFromJson(Object? json) =>
      JsonReader.of(json, 'alerts').list('items', Alert.fromJson);

  /// An alert id goes into a path (`DELETE /alerts/{id}`), so only plain ids
  /// are accepted.
  static bool isId(String id) => _id.hasMatch(id);

  static final RegExp _id = RegExp(r'^[A-Za-z0-9_-]{1,64}$');

  final String id;
  final String ticker;
  final AlertType type;

  /// The Yes price of a custom alert; null for the others.
  final Price? threshold;

  /// UTC.
  final DateTime createdAt;
}

/// The body of `POST /alerts`. The data source sends only a valid one.
final class NewAlert {
  const NewAlert({required this.ticker, required this.type, this.threshold});

  final String ticker;
  final AlertType type;
  final Price? threshold;

  /// A market ticker, and a threshold between 0 and 1 exactly when the alert
  /// is custom.
  bool get isValid =>
      Validators.isMarketTicker(ticker) &&
      switch (threshold) {
        null => !type.isCustom,
        final price => type.isCustom && _isThreshold(price),
      };

  Map<String, Object?> toJson() => <String, Object?>{
    'ticker': ticker,
    'type': type.wire,
    if (threshold case final price?) 'threshold': price.toJson(),
  };
}

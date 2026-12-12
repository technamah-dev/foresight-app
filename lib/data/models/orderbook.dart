import 'package:foresight/core/utils/validators.dart';
import 'package:foresight/data/models/json_reader.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/price.dart';

/// One price level of the book: how many contracts are bid at a price.
final class OrderbookLevel {
  const OrderbookLevel({required this.price, required this.quantity});

  factory OrderbookLevel.fromJson(Object? json, String field) {
    final reader = JsonReader.of(json, field);
    return OrderbookLevel(
      price:
          Price.fromJson(reader['price'], '$field price') ??
          (throw FormatException('$field price is missing')),
      quantity:
          Quantity.fromJson(reader['quantity'], '$field quantity') ??
          (throw FormatException('$field quantity is missing')),
    );
  }

  final Price price;
  final Quantity quantity;
}

/// `GET /markets/{ticker}/orderbook`. Kalshi's book holds bids only, so each
/// side's ask is implied by the other side's best bid: Yes ask = 1 − best No
/// bid (build prompt §6). The server computes the implied asks; the app shows
/// them and never adjusts a price.
final class Orderbook {
  const Orderbook({
    required this.ticker,
    required this.yesBids,
    required this.noBids,
    this.impliedYesAsk,
    this.impliedNoAsk,
  });

  factory Orderbook.fromJson(Object? json) {
    final reader = JsonReader.of(json, 'orderbook');
    final ticker = reader.required<String>('ticker');
    if (!Validators.isMarketTicker(ticker)) {
      throw const FormatException('ticker is not a market ticker');
    }
    return Orderbook(
      ticker: ticker,
      yesBids: _levels(reader['yesBids'], 'yesBids'),
      noBids: _levels(reader['noBids'], 'noBids'),
      impliedYesAsk: Price.fromJson(reader['impliedYesAsk'], 'impliedYesAsk'),
      impliedNoAsk: Price.fromJson(reader['impliedNoAsk'], 'impliedNoAsk'),
    );
  }

  final String ticker;

  /// Best (highest) first, as the server sends them.
  final List<OrderbookLevel> yesBids;
  final List<OrderbookLevel> noBids;

  /// Null when the other side has no bids: nothing to buy at.
  final Price? impliedYesAsk;
  final Price? impliedNoAsk;

  /// What one contract of [side] costs now, or null when there is no ask.
  Price? askFor(MarketSide side) => switch (side) {
    MarketSide.yes => impliedYesAsk,
    MarketSide.no => impliedNoAsk,
  };

  static List<OrderbookLevel> _levels(Object? json, String field) =>
      switch (json) {
        null => const <OrderbookLevel>[],
        final List<Object?> list => List<OrderbookLevel>.unmodifiable(
          list.map((level) => OrderbookLevel.fromJson(level, field)),
        ),
        _ => throw FormatException('$field is not a list'),
      };
}

import 'package:foresight/core/utils/validators.dart';
import 'package:foresight/data/models/json_reader.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/price.dart';

/// `GET /markets/{ticker}/orderbook`: the top of the book only, what one
/// contract of each side costs now. Our Kalshi licence is Basic Display Tier,
/// Level 1 (top-of-book data), so the server sends no depth, levels or
/// quantities (Sprint 25). Kalshi's book holds bids only, so each side's ask
/// is implied by the other side's best bid: Yes ask = 1 − best No bid (build
/// prompt §6). The app shows the asks and never adjusts a price.
final class Orderbook {
  const Orderbook({
    required this.ticker,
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
      impliedYesAsk: Price.fromJson(reader['impliedYesAsk'], 'impliedYesAsk'),
      impliedNoAsk: Price.fromJson(reader['impliedNoAsk'], 'impliedNoAsk'),
    );
  }

  final String ticker;

  /// Null when no one sells that side: nothing to buy at.
  final Price? impliedYesAsk;
  final Price? impliedNoAsk;

  /// What one contract of [side] costs now, or null when there is no ask.
  Price? askFor(MarketSide side) => switch (side) {
    MarketSide.yes => impliedYesAsk,
    MarketSide.no => impliedNoAsk,
  };
}

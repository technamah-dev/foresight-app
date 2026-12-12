import 'package:foresight/core/utils/validators.dart';
import 'package:foresight/data/models/json_reader.dart';
import 'package:foresight/data/models/price.dart';

/// A live price update for one market, from the realtime socket's `ticker`
/// message. Fields the message leaves out are null and keep their old value.
final class MarketTick {
  const MarketTick({
    required this.ticker,
    this.yesBid,
    this.yesAsk,
    this.lastPrice,
    this.volume,
    this.openInterest,
    this.time,
  });

  factory MarketTick.fromJson(Object? json) {
    final reader = JsonReader.of(json, 'tick');
    final ticker = reader.required<String>('ticker');
    if (!Validators.isMarketTicker(ticker)) {
      throw const FormatException('ticker is not a market ticker');
    }
    final seconds = reader.optional<int>('ts');
    return MarketTick(
      ticker: ticker,
      yesBid: Price.fromJson(reader['yesBid'], 'yesBid'),
      yesAsk: Price.fromJson(reader['yesAsk'], 'yesAsk'),
      lastPrice: Price.fromJson(reader['lastPrice'], 'lastPrice'),
      volume: Quantity.fromJson(reader['volume'], 'volume'),
      openInterest: Quantity.fromJson(reader['openInterest'], 'openInterest'),
      time: seconds == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(seconds * 1000, isUtc: true),
    );
  }

  final String ticker;
  final Price? yesBid;
  final Price? yesAsk;
  final Price? lastPrice;
  final Quantity? volume;
  final Quantity? openInterest;

  /// When the exchange sent it, UTC.
  final DateTime? time;
}

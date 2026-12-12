import 'package:foresight/data/models/candle.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/price.dart';

const Object _unset = Object();

Price? _price(Object? value, int percent) =>
    identical(value, _unset) ? Price(percent * 100) : value as Price?;

/// A market for widget tests: sample data, open, priced Yes 41 / No 59, a
/// 42% chance, up three points on the day. Pass null to leave a price out.
MarketSummary sampleMarket({
  String title = 'Will the sample index close above 100 on Jan 13?',
  String category = 'economy',
  MarketStatus status = MarketStatus.open,
  Object? yesAsk = _unset,
  Object? noAsk = _unset,
  Object? lastPrice = _unset,
  Object? previousPrice = _unset,
  Quantity? volume24h,
  Quantity? volume,
  DateTime? closeTime,
}) => MarketSummary(
  ticker: 'SAMPLE-IDX-27JAN13',
  eventTicker: 'SAMPLE-IDX-27JAN',
  seriesTicker: 'SAMPLE-IDX',
  title: title,
  category: category,
  status: status,
  yesAsk: _price(yesAsk, 41),
  noAsk: _price(noAsk, 59),
  lastPrice: _price(lastPrice, 42),
  previousPrice: _price(previousPrice, 39),
  volume24h: volume24h,
  volume: volume,
  closeTime: closeTime,
);

/// Hourly chart points from [percents], starting at a fixed instant.
List<ChartPoint> samplePoints(List<int> percents) => <ChartPoint>[
  for (final (index, percent) in percents.indexed)
    (
      time: DateTime.utc(2027, 1, 12).add(Duration(hours: index)),
      chance: Price(percent * 100),
    ),
];

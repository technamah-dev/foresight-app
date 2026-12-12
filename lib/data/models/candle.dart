import 'package:foresight/core/utils/validators.dart';
import 'package:foresight/data/models/json_reader.dart';
import 'package:foresight/data/models/price.dart';

/// The chart ranges `GET /markets/{ticker}/candles?range=` accepts.
enum CandleRange {
  day('1D'),
  week('1W'),
  month('1M'),
  all('ALL');

  CandleRange(this.apiValue);

  final String apiValue;

  static CandleRange parse(String raw) {
    for (final range in values) {
      if (range.apiValue == raw) return range;
    }
    throw const FormatException('range is not a candle range');
  }
}

/// One period of a market's price history.
final class Candle {
  const Candle({
    required this.time,
    this.priceClose,
    this.yesBidClose,
    this.yesAskClose,
    this.volume,
    this.openInterest,
  });

  factory Candle.fromJson(Object? json) {
    final reader = JsonReader.of(json, 'candle');
    final seconds = reader.required<int>('ts');
    return Candle(
      time: DateTime.fromMillisecondsSinceEpoch(seconds * 1000, isUtc: true),
      priceClose: Price.fromJson(reader['priceClose'], 'priceClose'),
      yesBidClose: Price.fromJson(reader['yesBidClose'], 'yesBidClose'),
      yesAskClose: Price.fromJson(reader['yesAskClose'], 'yesAskClose'),
      volume: Quantity.fromJson(reader['volume'], 'volume'),
      openInterest: Quantity.fromJson(reader['openInterest'], 'openInterest'),
    );
  }

  /// The end of the period, UTC.
  final DateTime time;

  /// The last trade in the period; null when nothing traded.
  final Price? priceClose;
  final Price? yesBidClose;
  final Price? yesAskClose;
  final Quantity? volume;
  final Quantity? openInterest;

  /// The chance to draw: the closing trade, or halfway between the closing
  /// Yes bid and ask when nothing traded. Null when neither is known.
  Price? get point {
    final close = priceClose;
    if (close != null) return close;
    final bid = yesBidClose;
    final ask = yesAskClose;
    return bid != null && ask != null ? Price.midpoint(bid, ask) : null;
  }
}

/// A point on the probability chart.
typedef ChartPoint = ({DateTime time, Price chance});

/// The answer to `GET /markets/{ticker}/candles`.
final class CandleSeries {
  const CandleSeries({
    required this.ticker,
    required this.range,
    required this.periodMinutes,
    required this.candles,
  });

  factory CandleSeries.fromJson(Object? json) {
    final reader = JsonReader.of(json, 'candles');
    final ticker = reader.required<String>('ticker');
    if (!Validators.isMarketTicker(ticker)) {
      throw const FormatException('ticker is not a market ticker');
    }
    final periodMinutes = reader.required<int>('periodMinutes');
    if (periodMinutes < 1) {
      throw const FormatException('periodMinutes is out of range');
    }
    final candles = switch (reader['candles']) {
      final List<Object?> list =>
        list.map(Candle.fromJson).toList()
          ..sort((a, b) => a.time.compareTo(b.time)),
      _ => throw const FormatException('candles is not a list'),
    };
    return CandleSeries(
      ticker: ticker,
      range: CandleRange.parse(reader.required<String>('range')),
      periodMinutes: periodMinutes,
      candles: List<Candle>.unmodifiable(candles),
    );
  }

  final String ticker;
  final CandleRange range;
  final int periodMinutes;

  /// Oldest first.
  final List<Candle> candles;

  /// What the chart draws, oldest first: candles with nothing to draw are
  /// left out.
  List<ChartPoint> get points => <ChartPoint>[
    for (final candle in candles)
      if (candle.point case final chance?) (time: candle.time, chance: chance),
  ];
}

import 'dart:math';

import 'package:foresight/data/datasources/mock/fixture_loader.dart';
import 'package:foresight/data/models/candle.dart';
import 'package:foresight/data/models/price.dart';

/// Each market's current Yes price in the dev flavour, in whole cents, so the
/// mock live prices and the mock API agree (Sprint 21 spec M0, M1).
///
/// The live walk writes every tick here; a market nobody has watched yet is
/// at its fixture's last price. Dev only, and forgotten when the app stops.
final class MockMarketPrices {
  MockMarketPrices(this._fixtures, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final FixtureLoader _fixtures;
  final DateTime Function() _now;
  final Map<String, int> _cents = <String, int>{};
  final Map<String, Map<String, Object?>> _details =
      <String, Map<String, Object?>>{};

  /// The walk stays between these, so both bids and both asks exist.
  static const int lowest = 2;
  static const int highest = 98;

  /// The fixture of a market's detail answer.
  static String detailFixture(String ticker) => 'markets/detail/$ticker.json';

  /// The price the live walk last wrote, if it has run for [ticker].
  int? recorded(String ticker) => _cents[ticker];

  void record(String ticker, int cents) =>
      _cents[ticker] = cents.clamp(lowest, highest);

  /// A copy of the market's detail fixture; null when the market doesn't
  /// exist.
  Future<Map<String, Object?>?> detail(String ticker) async {
    final cached = _details[ticker];
    if (cached != null) return <String, Object?>{...cached};
    final Object? json;
    try {
      json = await _fixtures.loadJson(detailFixture(ticker));
    } on Object {
      return null;
    }
    if (json is! Map<String, Object?>) return null;
    _details[ticker] = json;
    return <String, Object?>{...json};
  }

  /// The current price in cents; null when the market doesn't exist.
  Future<int?> current(String ticker) async {
    final known = _cents[ticker];
    if (known != null) return known;
    final market = await detail(ticker);
    if (market == null) return null;
    return fixtureCents(market);
  }

  /// The fixture's last price, else halfway between its bid and ask, else
  /// 50 cents; inside [lowest] and [highest].
  static int fixtureCents(Map<String, Object?> market) {
    int? cents(String key) => switch (market[key]) {
      final String raw => (Price.parse(raw, key).tenThousandths / 100).round(),
      _ => null,
    };
    final bid = cents('yesBid');
    final ask = cents('yesAsk');
    final value =
        cents('lastPrice') ??
        (bid != null && ask != null ? (bid + ask) ~/ 2 : 50);
    return value.clamp(lowest, highest);
  }

  /// [market] with the bids, asks and last price of [cents], a one-cent
  /// spread each side. A market that isn't open keeps its own prices.
  static Map<String, Object?> withPrice(
    Map<String, Object?> market,
    int cents,
  ) {
    if (market['status'] != 'open') return market;
    return <String, Object?>{
      ...market,
      'yesBid': price(cents - 1),
      'yesAsk': price(cents + 1),
      'noBid': price(99 - cents),
      'noAsk': price(101 - cents),
      'lastPrice': price(cents),
    };
  }

  /// A list or detail answer's market with its current price, if the walk
  /// has run for it; otherwise as the fixture has it.
  Map<String, Object?> live(Map<String, Object?> market) {
    final ticker = market['ticker'];
    final cents = ticker is String ? _cents[ticker] : null;
    return cents == null ? market : withPrice(market, cents);
  }

  /// The API's price form for whole [cents].
  static String price(int cents) => Price(cents * 100).toJson();

  /// Three levels each side around [cents], so the implied Yes ask is one
  /// cent above it (Sprint 4 spec §3: implied ask = 1 − the other best bid).
  static Map<String, Object?> orderbook(String ticker, int cents) {
    final random = Random(stableHash(ticker) ^ cents);
    List<Map<String, Object?>> levels(int best) => <Map<String, Object?>>[
      for (final step in const <int>[0, 1, 3])
        if (best - step >= 1)
          <String, Object?>{
            'price': price(best - step),
            'quantity': '${50 + random.nextInt(450)}.00',
          },
    ];
    return <String, Object?>{
      'ticker': ticker,
      'yesBids': levels(cents - 1),
      'noBids': levels(99 - cents),
      'impliedYesAsk': price(cents + 1),
      'impliedNoAsk': price(101 - cents),
    };
  }

  /// A price history seeded by the ticker and range that ends at [cents] in
  /// the period holding now.
  Map<String, Object?> candles(
    String ticker,
    int cents,
    CandleRange range, {
    required int openInterest,
  }) {
    final (count, minutes) = switch (range) {
      CandleRange.day => (24, 60),
      CandleRange.week => (42, 240),
      CandleRange.month => (30, 1440),
      CandleRange.all => (90, 1440),
    };
    final period = minutes * 60;
    final nowSeconds = _now().toUtc().millisecondsSinceEpoch ~/ 1000;
    final last = nowSeconds - nowSeconds % period;
    final random = Random(stableHash(ticker) ^ range.index);
    // Walk back from now, so the last candle is the current price.
    final closes = List<int>.filled(count, cents);
    for (var i = count - 2; i >= 0; i--) {
      closes[i] = (closes[i + 1] + random.nextInt(5) - 2).clamp(
        lowest,
        highest,
      );
    }
    return <String, Object?>{
      'ticker': ticker,
      'range': range.apiValue,
      'periodMinutes': minutes,
      'candles': <Map<String, Object?>>[
        for (var i = 0; i < count; i++)
          <String, Object?>{
            'ts': last - (count - 1 - i) * period,
            'priceClose': price(closes[i]),
            'yesBidClose': price(closes[i] - 1),
            'yesAskClose': price(closes[i] + 1),
            'volume': '${20 + random.nextInt(80)}.00',
            'openInterest': '$openInterest.00',
          },
      ],
    };
  }

  /// FNV-1a: the same seed for a ticker on every run and platform.
  static int stableHash(String value) {
    var hash = 0x811c9dc5;
    for (final unit in value.codeUnits) {
      hash = ((hash ^ unit) * 0x01000193) & 0xffffffff;
    }
    return hash;
  }
}

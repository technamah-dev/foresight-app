import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/domain/discover.dart';

MarketSummary _market(
  String ticker, {
  String? volume24h,
  String status = 'open',
}) => MarketSummary.fromJson(<String, Object?>{
  'ticker': ticker,
  'eventTicker': 'KX',
  'seriesTicker': 'KXS',
  'title': 'Title',
  'category': 'economy',
  'status': status,
  'volume24h': volume24h,
});

List<String> _tickers(List<MarketSummary> markets) =>
    markets.map((market) => market.ticker).toList();

void main() {
  test('the busiest open market is featured, the next five trend', () {
    final discover = Discover.from(<MarketSummary>[
      for (var i = 1; i <= 8; i++) _market('M$i', volume24h: '$i.00'),
    ]);

    expect(discover.featured!.ticker, 'M8');
    expect(_tickers(discover.trending), <String>['M7', 'M6', 'M5', 'M4', 'M3']);
    expect(discover.isEmpty, isFalse);
    expect(() => discover.trending.add(_market('X')), throwsUnsupportedError);
  });

  test('only open markets; equal volume keeps the server order', () {
    final discover = Discover.from(<MarketSummary>[
      _market('CLOSED', volume24h: '900.00', status: 'closed'),
      _market('SETTLED', volume24h: '800.00', status: 'settled'),
      _market('SOON', volume24h: '700.00', status: 'upcoming'),
      _market('A', volume24h: '10.00'),
      _market('B', volume24h: '10.00'),
      _market('UNKNOWN'),
      _market('C', volume24h: '0.00'),
    ]);

    expect(discover.featured!.ticker, 'A');
    expect(_tickers(discover.trending), <String>['B', 'C', 'UNKNOWN']);
  });

  test('a fractional volume still ranks exactly', () {
    final discover = Discover.from(<MarketSummary>[
      _market('LOW', volume24h: '10.01'),
      _market('HIGH', volume24h: '10.02'),
    ]);

    expect(discover.featured!.ticker, 'HIGH');
  });

  test('no open market, nothing to show', () {
    final discover = Discover.from(<MarketSummary>[
      _market('CLOSED', volume24h: '1.00', status: 'closed'),
    ]);

    expect(discover.featured, isNull);
    expect(discover.trending, isEmpty);
    expect(discover.isEmpty, isTrue);
    expect(Discover.from(const <MarketSummary>[]).isEmpty, isTrue);
  });

  test('the trending list can be shorter', () {
    final discover = Discover.from(<MarketSummary>[
      _market('A', volume24h: '3.00'),
      _market('B', volume24h: '2.00'),
      _market('C', volume24h: '1.00'),
    ], trendingCount: 1);

    expect(_tickers(discover.trending), <String>['B']);
    expect(Discover.defaultTrendingCount, 5);
  });
}

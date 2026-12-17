import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/data/datasources/mock/fixture_loader.dart';
import 'package:foresight/data/datasources/mock/mock_market_prices.dart';
import 'package:foresight/data/models/candle.dart';

import '../../../helpers/disk_asset_bundle.dart';

const _cpi = 'SAMPLE-CPI-27JAN';

void main() {
  final now = DateTime.utc(2026, 12, 17, 10, 30);
  late MockMarketPrices prices;

  setUp(() {
    prices = MockMarketPrices(
      FixtureLoader(bundle: DiskAssetBundle()),
      now: () => now,
    );
  });

  test('a market starts at its fixture price, then the recorded one', () async {
    expect(prices.recorded(_cpi), isNull);
    expect(await prices.current(_cpi), 42);
    prices.record(_cpi, 99);
    expect(await prices.current(_cpi), MockMarketPrices.highest);
    prices.record(_cpi, 0);
    expect(prices.recorded(_cpi), MockMarketPrices.lowest);
    expect(await prices.current('SAMPLE-NOPE'), isNull);
    expect(await prices.detail('SAMPLE-NOPE'), isNull);
  });

  test('the detail is a copy each time', () async {
    final first = (await prices.detail(_cpi))!..['status'] = 'closed';
    expect(first['status'], 'closed');
    expect((await prices.detail(_cpi))!['status'], 'open');
  });

  test('the fixture price falls back to the spread, then 50 cents', () {
    expect(
      MockMarketPrices.fixtureCents(<String, Object?>{
        'yesBid': '0.3000',
        'yesAsk': '0.3400',
      }),
      32,
    );
    expect(MockMarketPrices.fixtureCents(<String, Object?>{}), 50);
    expect(
      MockMarketPrices.fixtureCents(<String, Object?>{'lastPrice': '0.9900'}),
      MockMarketPrices.highest,
    );
  });

  test('only an open market takes the live price', () {
    final open = <String, Object?>{'ticker': _cpi, 'status': 'open'};
    expect(MockMarketPrices.withPrice(open, 50), <String, Object?>{
      ...open,
      'yesBid': '0.4900',
      'yesAsk': '0.5100',
      'noBid': '0.4900',
      'noAsk': '0.5100',
      'lastPrice': '0.5000',
    });
    final settled = <String, Object?>{'ticker': _cpi, 'status': 'settled'};
    expect(MockMarketPrices.withPrice(settled, 50), same(settled));
    // Not walked yet: as the fixture has it.
    expect(prices.live(open), same(open));
    expect(prices.live(<String, Object?>{'ticker': 7}), isNotNull);
  });

  test('the book has three levels each side at the lowest price', () {
    final book = MockMarketPrices.orderbook(_cpi, MockMarketPrices.lowest);
    expect(book['yesBids'], hasLength(1));
    expect(book['noBids'], hasLength(3));
    expect(book['impliedYesAsk'], '0.0300');
    expect(book['impliedNoAsk'], '0.9900');
  });

  test('each range has its own periods, ending now', () {
    final nowSeconds = now.millisecondsSinceEpoch ~/ 1000;
    for (final (range, count, minutes) in <(CandleRange, int, int)>[
      (CandleRange.day, 24, 60),
      (CandleRange.week, 42, 240),
      (CandleRange.month, 30, 1440),
      (CandleRange.all, 90, 1440),
    ]) {
      final series = prices.candles(_cpi, 42, range, openInterest: 7000);
      final candles = series['candles']! as List<Map<String, Object?>>;
      expect(candles, hasLength(count), reason: range.apiValue);
      expect(series['periodMinutes'], minutes);
      final last = candles.last['ts']! as int;
      expect(last <= nowSeconds && nowSeconds - last < minutes * 60, isTrue);
      expect(candles.last['priceClose'], '0.4200');
      expect(candles.first['openInterest'], '7000.00');
    }
  });

  test('the same ticker gives the same history every run', () {
    Object? history() =>
        prices.candles(_cpi, 42, CandleRange.day, openInterest: 0)['candles'];
    expect(history(), history());
  });
}

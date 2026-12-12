import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/data/datasources/mock/fixture_loader.dart';
import 'package:foresight/data/models/candle.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/market_page.dart';
import 'package:foresight/data/models/market_query.dart';
import 'package:foresight/data/models/market_tick.dart';
import 'package:foresight/data/models/price.dart';

typedef _Json = Map<String, Object?>;

_Json _fixture(String path) =>
    jsonDecode(File('${FixtureLoader.root}/$path').readAsStringSync()) as _Json;

/// The smallest market the BFF can send: every nullable field null.
_Json _bare() => <String, Object?>{
  'ticker': 'KX-1',
  'eventTicker': 'KX',
  'seriesTicker': 'KXS',
  'title': 'Title',
  'category': 'economy',
  'status': 'open',
};

Price _p(String raw) => Price.parse(raw, 'test');

Matcher _formatError(String field) => isA<FormatException>().having(
  (error) => error.message,
  'message',
  startsWith(field),
);

void main() {
  group('Price', () {
    test('toJson writes four places, and parses back', () {
      for (final (tenThousandths, text) in <(int, String)>[
        (0, '0.0000'),
        (6000, '0.6000'),
        (4150, '0.4150'),
        (5, '0.0005'),
        (10000, '1.0000'),
      ]) {
        final price = Price(tenThousandths);
        expect(price.toJson(), text);
        expect(Price.parse(price.toJson(), 'price'), price);
      }
    });

    test('parses dollar strings exactly', () {
      expect(_p('0.41').tenThousandths, 4100);
      expect(_p('0.4100').tenThousandths, 4100);
      expect(_p('0.0001').tenThousandths, 1);
      expect(_p('0.4150').tenThousandths, 4150);
      expect(_p('0'), Price.zero);
      expect(_p('1'), Price.one);
      expect(_p('1.0000'), Price.one);
    });

    test('rejects anything else, naming the field and not the value', () {
      for (final raw in <String>[
        '',
        '1.0001',
        '2',
        '-0.41',
        '+0.41',
        '.41',
        '0.',
        '0.41000',
        ' 0.41',
        '0,41',
        '4e-1',
        'NaN',
      ]) {
        expect(
          () => Price.parse(raw, 'yesBid'),
          throwsA(_formatError('yesBid')),
          reason: raw,
        );
      }
      try {
        Price.parse('0.123456', 'yesBid');
      } on FormatException catch (error) {
        expect(error.message, isNot(contains('0.123456')));
      }
    });

    test('from JSON: null stays null, other types are errors', () {
      expect(Price.fromJson(null, 'yesBid'), isNull);
      expect(Price.fromJson('0.5', 'yesBid'), Price(5000));
      expect(
        () => Price.fromJson(0.5, 'yesBid'),
        throwsA(_formatError('yesBid')),
      );
      expect(() => Price.fromJson(1, 'yesBid'), throwsFormatException);
    });

    test('checks its range', () {
      expect(() => Price(-1), throwsRangeError);
      expect(() => Price(10001), throwsRangeError);
      expect(Price(10000), Price.one);
    });

    test('complement, midpoint, percent, fraction and order', () {
      expect(_p('0.0200').complement, _p('0.98'));
      expect(Price.zero.complement, Price.one);
      expect(Price.midpoint(_p('0.41'), _p('0.43')), _p('0.42'));
      expect(Price.midpoint(_p('0.0001'), _p('0.0002')), _p('0.0001'));
      expect(_p('0.4150').percent, 42);
      expect(_p('0.4149').percent, 41);
      expect(_p('0.995').percent, 100);
      expect(_p('0.25').fraction, 0.25);
      expect(_p('0.41') < _p('0.42'), isTrue);
      expect(_p('0.42') <= _p('0.42'), isTrue);
      expect(_p('0.43') > _p('0.42'), isTrue);
      expect(_p('0.42') >= _p('0.43'), isFalse);
    });
  });

  group('Quantity', () {
    test('parses fixed-point strings exactly', () {
      expect(Quantity.parse('18250.00', 'volume').whole, 18250);
      expect(Quantity.parse('0.50', 'volume').whole, 0);
      expect(Quantity.parse('7', 'volume').tenThousandths, 70000);
      expect(Quantity.whole(3), Quantity.parse('3.00', 'volume'));
      expect(Quantity.fromJson(null, 'volume'), isNull);
    });

    test('rejects signs, floats and numbers too large to hold', () {
      for (final raw in <String>['-1', '1e3', '123456789012345', '1.23456']) {
        expect(
          () => Quantity.parse(raw, 'volume'),
          throwsA(_formatError('volume')),
          reason: raw,
        );
      }
      expect(() => Quantity.fromJson(12, 'volume'), throwsFormatException);
      expect(() => Quantity.whole(-1), throwsRangeError);
    });
  });

  group('MarketStatus and MarketCategory', () {
    test('a status the app does not know is unknown', () {
      expect(MarketStatus.parse('open'), MarketStatus.open);
      expect(MarketStatus.parse('settled'), MarketStatus.settled);
      expect(MarketStatus.parse('upcoming'), MarketStatus.upcoming);
      expect(MarketStatus.parse('paused'), MarketStatus.unknown);
    });

    test('categories outside Phase 1 have no label', () {
      expect(MarketCategory.tryParse('crypto'), MarketCategory.crypto);
      expect(MarketCategory.tryParse('sports'), isNull);
      expect(MarketCategory.weather.apiValue, 'weather');
    });
  });

  group('SettlementSource', () {
    test('keeps only absolute https links', () {
      SettlementSource source(Object? url) => SettlementSource.fromJson(
        <String, Object?>{'name': 'Agency', 'url': url},
      );

      expect(
        source('https://example.com/a').url,
        Uri.parse('https://example.com/a'),
      );
      for (final url in <String?>[
        null,
        'http://example.com/a',
        'javascript:alert(1)',
        'intent://x',
        '/relative',
        'https://',
      ]) {
        expect(source(url).url, isNull, reason: url);
      }
      expect(source(null).name, 'Agency');
      expect(
        () => SettlementSource.fromJson(<String, Object?>{'url': null}),
        throwsFormatException,
      );
    });
  });

  group('MarketSummary', () {
    test('reads the BFF fields from the fixture', () {
      final page = _fixture('markets/list.json');
      final market = MarketSummary.fromJson(
        (page['markets']! as List<Object?>).first,
      );

      expect(market.ticker, 'SAMPLE-CPI-27JAN');
      expect(market.knownCategory, MarketCategory.economy);
      expect(market.isOpen, isTrue);
      expect(market.yesSubTitle, '[Sample] Above 0.3%');
      expect(market.closeTime, DateTime.utc(2027, 1, 13, 13, 25));
      expect(market.yesBid, _p('0.41'));
      expect(market.noAsk, _p('0.59'));
      expect(market.volume!.whole, 18250);
      expect(market.result, isNull);
    });

    test('every nullable field may be null', () {
      final market = MarketSummary.fromJson(_bare());

      expect(market.yesBid, isNull);
      expect(market.closeTime, isNull);
      expect(market.volume24h, isNull);
      expect(market.chance, isNull);
      expect(market.chanceChange, isNull);
    });

    test('rejects a bad ticker, a missing field or a wrong type', () {
      expect(
        () => MarketSummary.fromJson(_bare()..['ticker'] = 'kx/../me'),
        throwsA(_formatError('ticker')),
      );
      expect(
        () => MarketSummary.fromJson(_bare()..remove('title')),
        throwsA(_formatError('title')),
      );
      expect(
        () => MarketSummary.fromJson(_bare()..['yesBid'] = 0.41),
        throwsA(_formatError('yesBid')),
      );
      expect(
        () => MarketSummary.fromJson(_bare()..['closeTime'] = 'soon'),
        throwsA(_formatError('closeTime')),
      );
      expect(() => MarketSummary.fromJson('nope'), throwsFormatException);
    });

    test('an unknown status or category still reads', () {
      final market = MarketSummary.fromJson(
        _bare()
          ..['status'] = 'halted'
          ..['category'] = 'sports',
      );

      expect(market.status, MarketStatus.unknown);
      expect(market.isOpen, isFalse);
      expect(market.knownCategory, isNull);
    });

    test('the chance is the last trade, else the middle of bid and ask', () {
      MarketSummary market(_Json extra) =>
          MarketSummary.fromJson(_bare()..addAll(extra));

      expect(
        market(<String, Object?>{
          'lastPrice': '0.40',
          'yesBid': '0.41',
          'yesAsk': '0.45',
        }).chance,
        _p('0.40'),
      );
      expect(
        market(<String, Object?>{'yesBid': '0.41', 'yesAsk': '0.45'}).chance,
        _p('0.43'),
      );
      expect(market(<String, Object?>{'yesBid': '0.41'}).chance, isNull);
      expect(
        market(<String, Object?>{'lastPrice': '0.42', 'previousPrice': '0.39'})
            .chanceChange,
        300,
      );
      expect(
        market(<String, Object?>{'lastPrice': '0.35', 'previousPrice': '0.39'})
            .chanceChange,
        -400,
      );
    });

    test('a tick moves the Yes side and mirrors the No side', () {
      final before = MarketSummary.fromJson(
        _bare()..addAll(<String, Object?>{
          'yesBid': '0.41',
          'yesAsk': '0.43',
          'noBid': '0.57',
          'noAsk': '0.59',
          'lastPrice': '0.42',
          'previousPrice': '0.39',
          'volume': '100.00',
          'volume24h': '10.00',
          'openInterest': '50.00',
        }),
      );

      final after = before.applyTick(
        MarketTick(
          ticker: 'KX-1',
          yesBid: _p('0.44'),
          yesAsk: _p('0.46'),
          lastPrice: _p('0.45'),
          volume: Quantity.whole(120),
        ),
      );

      expect(after.yesBid, _p('0.44'));
      expect(after.yesAsk, _p('0.46'));
      expect(after.noBid, _p('0.54'));
      expect(after.noAsk, _p('0.56'));
      expect(after.lastPrice, _p('0.45'));
      expect(after.volume, Quantity.whole(120));
      expect(after.openInterest, before.openInterest, reason: 'not in tick');
      expect(after.previousPrice, before.previousPrice);
      expect(after.volume24h, before.volume24h);
      expect(after.ticker, before.ticker);
      expect(after.title, before.title);
      expect(after.status, before.status);

      final unchanged = before.applyTick(const MarketTick(ticker: 'KX-1'));
      expect(unchanged.noBid, before.noBid);
      expect(unchanged.noAsk, before.noAsk);
      expect(unchanged.lastPrice, before.lastPrice);
    });
  });

  group('MarketDetail', () {
    test('reads the summary and the rules from one flat object', () {
      final detail = MarketDetail.fromJson(
        _fixture('markets/detail/SAMPLE-CPI-27JAN.json'),
      );

      expect(detail.market.ticker, 'SAMPLE-CPI-27JAN');
      expect(detail.rulesPrimary, startsWith('[Sample rules] '));
      expect(detail.settlementSources.single.name, startsWith('[Sample] '));
      expect(
        detail.settlementSources.single.url,
        Uri.parse('https://example.com/sample-statistics'),
      );
      expect(detail.canCloseEarly, isFalse);
      expect(detail.latestExpirationTime, isNotNull);
      expect(
        () => detail.settlementSources.add(detail.settlementSources.first),
        throwsUnsupportedError,
      );
    });

    test('rules and sources are optional; a bad list is an error', () {
      final bare = MarketDetail.fromJson(_bare());
      expect(bare.rulesPrimary, isNull);
      expect(bare.settlementSources, isEmpty);
      expect(
        () => MarketDetail.fromJson(_bare()..['settlementSources'] = 'x'),
        throwsA(_formatError('settlementSources')),
      );
    });

    test('a tick keeps the rules', () {
      final detail = MarketDetail.fromJson(
        _fixture('markets/detail/SAMPLE-CPI-27JAN.json'),
      );

      final after = detail.applyTick(
        MarketTick(ticker: detail.market.ticker, lastPrice: _p('0.5')),
      );

      expect(after.market.chance, _p('0.5'));
      expect(after.rulesPrimary, detail.rulesPrimary);
      expect(after.settlementSources, same(detail.settlementSources));
      expect(after.latestExpirationTime, detail.latestExpirationTime);
    });
  });

  group('MarketTick', () {
    test('reads a ticker message', () {
      final tick = MarketTick.fromJson(<String, Object?>{
        'type': 'ticker',
        'ticker': 'KX-1',
        'yesBid': '0.41',
        'yesAsk': '0.43',
        'lastPrice': '0.42',
        'volume': '10.00',
        'openInterest': '5.00',
        'ts': 1765450800,
      });

      expect(tick.yesBid, _p('0.41'));
      expect(tick.openInterest!.whole, 5);
      expect(tick.time, DateTime.utc(2025, 12, 11, 11));
    });

    test('missing fields are null; a bad ticker is an error', () {
      final tick = MarketTick.fromJson(<String, Object?>{'ticker': 'KX-1'});
      expect(tick.yesBid, isNull);
      expect(tick.time, isNull);
      expect(
        () => MarketTick.fromJson(<String, Object?>{'ticker': 'kx 1'}),
        throwsA(_formatError('ticker')),
      );
      for (final ts in <Object?>[-1, 9999999999999, '1', 1.5]) {
        expect(
          () => MarketTick.fromJson(<String, Object?>{
            'ticker': 'KX-1',
            'ts': ts,
          }),
          throwsA(_formatError('ts')),
          reason: '$ts',
        );
      }
    });
  });

  group('candles', () {
    test('ranges are the BFF spellings', () {
      expect(CandleRange.values.map((range) => range.apiValue), <String>[
        '1D',
        '1W',
        '1M',
        'ALL',
      ]);
      expect(CandleRange.parse('1W'), CandleRange.week);
      expect(() => CandleRange.parse('1w'), throwsA(_formatError('range')));
    });

    test('a candle draws its close, else the middle of bid and ask', () {
      Candle candle(_Json extra) =>
          Candle.fromJson(<String, Object?>{'ts': 0}..addAll(extra));

      expect(
        candle(<String, Object?>{
          'priceClose': '0.40',
          'yesBidClose': '0.30',
          'yesAskClose': '0.50',
        }).point,
        _p('0.40'),
      );
      expect(
        candle(<String, Object?>{'yesBidClose': '0.30', 'yesAskClose': '0.50'})
            .point,
        _p('0.40'),
      );
      expect(candle(<String, Object?>{'yesBidClose': '0.30'}).point, isNull);
      expect(candle(<String, Object?>{}).time, DateTime.utc(1970));
      expect(
        () => Candle.fromJson(<String, Object?>{'ts': '0'}),
        throwsA(_formatError('ts')),
      );
      for (final ts in <Object?>[null, -1, 8640000000001, 1e3]) {
        expect(
          () => Candle.fromJson(<String, Object?>{'ts': ts}),
          throwsA(_formatError('ts')),
          reason: '$ts',
        );
      }
      expect(
        Candle.fromJson(<String, Object?>{'ts': 8640000000000}).time,
        DateTime.fromMillisecondsSinceEpoch(8640000000000000, isUtc: true),
      );
    });

    test('a series sorts its candles and leaves out empty ones', () {
      final series = CandleSeries.fromJson(<String, Object?>{
        'ticker': 'KX-1',
        'range': '1W',
        'periodMinutes': 60,
        'candles': <Object?>[
          <String, Object?>{'ts': 7200, 'priceClose': '0.30'},
          <String, Object?>{'ts': 3600},
          <String, Object?>{'ts': 0, 'priceClose': '0.20'},
        ],
      });

      expect(series.range, CandleRange.week);
      expect(
        series.candles.map(
          (candle) => candle.time.millisecondsSinceEpoch ~/ 1000,
        ),
        <int>[0, 3600, 7200],
        reason: 'oldest first',
      );
      expect(series.candles.first.time, DateTime.utc(1970));
      expect(series.points.map((point) => point.chance), <Price>[
        _p('0.20'),
        _p('0.30'),
      ]);
      expect(series.points.first.time, DateTime.utc(1970));
    });

    test('the fixture reads, and bad series are errors', () {
      final fixture = _fixture('markets/candles.json');
      expect(CandleSeries.fromJson(fixture).points, hasLength(24));

      for (final (field, value) in <(String, Object?)>[
        ('periodMinutes', 0),
        ('candles', 'none'),
        ('ticker', 'bad ticker'),
        ('range', '2D'),
      ]) {
        expect(
          () => CandleSeries.fromJson(<String, Object?>{
            ...fixture,
            field: value,
          }),
          throwsA(_formatError(field)),
          reason: field,
        );
      }
    });
  });

  group('MarketQuery', () {
    test('normalises the search text', () {
      expect(MarketQuery(search: '  cpi  ').search, 'cpi');
      expect(MarketQuery(search: ' c ').search, isNull, reason: 'too short');
      expect(MarketQuery(search: '   ').search, isNull);
      expect(MarketQuery().search, isNull);
      expect(MarketQuery(search: 'a' * 80).search, hasLength(64));
      final emoji = '😀' * 70;
      expect(MarketQuery(search: emoji).search!.runes, hasLength(64));
    });

    test('keeps the limit within what the BFF accepts', () {
      expect(MarketQuery().limit, 20);
      expect(MarketQuery(limit: 0).limit, 1);
      expect(MarketQuery(limit: 500).limit, 100);
    });

    test('sends only what is set', () {
      expect(MarketQuery().queryParameters(), <String, Object>{'limit': 20});
      expect(
        MarketQuery(
          category: MarketCategory.crypto,
          search: 'btc',
          sort: MarketSort.closingSoon,
          limit: 50,
        ).queryParameters(cursor: 'abc'),
        <String, Object>{
          'category': 'crypto',
          'q': 'btc',
          'sort': 'close_time',
          'limit': 50,
          'cursor': 'abc',
        },
      );
    });

    test('equal queries are equal', () {
      expect(MarketQuery(search: ' btc '), MarketQuery(search: 'btc'));
      expect(
        MarketQuery(search: 'btc').hashCode,
        MarketQuery(search: 'btc').hashCode,
      );
      expect(
        MarketQuery(category: MarketCategory.crypto),
        isNot(MarketQuery(category: MarketCategory.economy)),
      );
      expect(MarketQuery(sort: MarketSort.volume), isNot(MarketQuery()));
      expect(MarketQuery(limit: 5), isNot(MarketQuery()));
    });
  });

  group('MarketPage', () {
    test('reads the markets and the cursor', () {
      final page = MarketPage.fromJson(_fixture('markets/list.json'));
      expect(page.markets, hasLength(3));
      expect(page.hasMore, isTrue);
      expect(page.markets.clear, throwsUnsupportedError);
    });

    test('an empty cursor is the last page; bad pages are errors', () {
      expect(
        MarketPage.fromJson(<String, Object?>{
          'markets': <Object?>[],
          'nextCursor': '',
        }).hasMore,
        isFalse,
      );
      expect(
        () => MarketPage.fromJson(<String, Object?>{'nextCursor': null}),
        throwsA(_formatError('markets')),
      );
      expect(
        () => MarketPage.fromJson(<String, Object?>{
          'markets': <Object?>[_bare()..['ticker'] = 'bad ticker'],
        }),
        throwsA(_formatError('ticker')),
      );
    });
  });
}

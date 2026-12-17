// The fixtures are the app's expectation of the backend (build spec 7 and
// Sprint 1 spec 4.3.5). The market fixtures follow the staging BFF's
// responses (Sprint 3 spec §2). This test pins their shapes and keeps them
// obviously sample data.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/security/redactor.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:foresight/data/datasources/mock/fixture_loader.dart';
import 'package:foresight/data/models/account.dart';
import 'package:foresight/data/models/ai_brief.dart';
import 'package:foresight/data/models/alert.dart';
import 'package:foresight/data/models/app_config.dart';
import 'package:foresight/data/models/candle.dart';
import 'package:foresight/data/models/limits.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/market_page.dart';
import 'package:foresight/data/models/orderbook.dart';
import 'package:foresight/data/models/points.dart';
import 'package:foresight/data/models/practice.dart';
import 'package:foresight/data/models/price.dart';
import 'package:foresight/data/models/referrals.dart';

typedef _Json = Map<String, Object?>;

const _tickers = <String>[
  'SAMPLE-CPI-27JAN',
  'SAMPLE-BTC-27JAN-100K',
  'SAMPLE-FILM-27-BESTPIC',
  'SAMPLE-NYC-SNOW-27JAN',
];

/// `MarketSummary` in the BFF (`src/markets/mapper.ts`).
const _summaryFields = <String>{
  'ticker',
  'eventTicker',
  'seriesTicker',
  'title',
  'eventTitle',
  'yesSubTitle',
  'noSubTitle',
  'category',
  'status',
  'openTime',
  'closeTime',
  'expectedExpirationTime',
  'yesBid',
  'yesAsk',
  'noBid',
  'noAsk',
  'lastPrice',
  'previousPrice',
  'volume',
  'volume24h',
  'openInterest',
  'result',
};

/// What `MarketDetail` adds to the summary.
const _detailFields = <String>{
  'eventSubtitle',
  'rulesPrimary',
  'rulesSecondary',
  'settlementSources',
  'canCloseEarly',
  'latestExpirationTime',
  'source',
};

/// The BFF's market prices: Kalshi dollar strings with four places.
final RegExp _dollars = RegExp(r'^[01]\.\d{4}$');

/// The BFF's contract counts: Kalshi fixed-point strings with two places.
final RegExp _fixedPoint = RegExp(r'^\d+\.\d{2}$');

final RegExp _decimal = RegExp(r'^-?\d+\.\d{2}$');
final RegExp _timestamp = RegExp(r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$');
final RegExp _lowerSnake = RegExp(r'^[a-z]+(?:_[a-z0-9]+)*$');
final RegExp _camelCase = RegExp(r'^[a-z][a-zA-Z0-9]*$');
final RegExp _email = RegExp(r'[\w.+-]+@[\w-]+(?:\.[\w-]+)+');

_Json _read(String relativePath) =>
    jsonDecode(File('${FixtureLoader.root}/$relativePath').readAsStringSync())
        as _Json;

List<_Json> _list(Object? value, String field) {
  expect(value, isA<List<Object?>>(), reason: field);
  return <_Json>[for (final item in value! as List<Object?>) item! as _Json];
}

void _hasKeys(_Json json, Set<String> keys, String where) =>
    expect(json.keys.toSet(), keys, reason: where);

/// A decimal string with two places, in cents.
int _cents(Object? value, String field) {
  expect(value, isA<String>(), reason: field);
  final text = value! as String;
  expect(_decimal.hasMatch(text), isTrue, reason: '$field: $text');
  final cents = int.parse(text.replaceAll('-', '').replaceAll('.', ''));
  return text.startsWith('-') ? -cents : cents;
}

/// A contract price, 0.01 to 0.99, in cents.
int _price(Object? value, String field) {
  final cents = _cents(value, field);
  expect(cents, inInclusiveRange(1, 99), reason: field);
  return cents;
}

DateTime _time(Object? value, String field) {
  expect(value, isA<String>(), reason: field);
  expect(
    _timestamp.hasMatch(value! as String),
    isTrue,
    reason: '$field: $value',
  );
  return DateTime.parse(value as String);
}

int _count(Object? value, String field, {int min = 0}) {
  expect(value, isA<int>(), reason: field);
  expect(value! as int, greaterThanOrEqualTo(min), reason: field);
  return value as int;
}

/// A market price as the BFF sends it ("0.4100"), 0.0001 to 0.9999, in
/// ten-thousandths.
int _marketPrice(Object? value, String field) {
  expect(value, isA<String>(), reason: field);
  final text = value! as String;
  expect(_dollars.hasMatch(text), isTrue, reason: '$field: $text');
  final units = int.parse(text.replaceAll('.', ''));
  expect(units, inInclusiveRange(1, 9999), reason: field);
  return units;
}

/// A contract count as the BFF sends it ("18250.00"), in hundredths.
int _fixedCount(Object? value, String field, {int min = 0}) {
  expect(value, isA<String>(), reason: field);
  final text = value! as String;
  expect(_fixedPoint.hasMatch(text), isTrue, reason: '$field: $text');
  final hundredths = int.parse(text.replaceAll('.', ''));
  expect(hundredths, greaterThanOrEqualTo(min * 100), reason: field);
  return hundredths;
}

void _checkMarket(_Json market, {required bool detail}) {
  final where = '${market['ticker']}';
  _hasKeys(market, <String>{
    ..._summaryFields,
    if (detail) ..._detailFields,
  }, where);
  for (final key in <String>['ticker', 'eventTicker', 'seriesTicker']) {
    expect(market[key], isA<String>(), reason: '$where $key');
    expect(market[key]! as String, startsWith('SAMPLE-'), reason: where);
  }
  expect(
    market['category'],
    isIn(<String>['economy', 'crypto', 'culture', 'weather']),
  );
  expect(
    market['status'],
    isIn(<String>['upcoming', 'open', 'closed', 'settled']),
  );
  expect(market['title']! as String, startsWith('[Sample] '));
  for (final key in <String>['eventTitle', 'yesSubTitle', 'noSubTitle']) {
    final value = market[key];
    if (value != null) {
      expect(value as String, startsWith('[Sample] '), reason: '$where $key');
    }
  }

  final yesBid = _marketPrice(market['yesBid'], '$where yesBid');
  final yesAsk = _marketPrice(market['yesAsk'], '$where yesAsk');
  final noBid = _marketPrice(market['noBid'], '$where noBid');
  final noAsk = _marketPrice(market['noAsk'], '$where noAsk');
  _marketPrice(market['lastPrice'], '$where lastPrice');
  _marketPrice(market['previousPrice'], '$where previousPrice');
  // The book has bids only: each ask is 1 minus the other side's bid.
  expect(yesAsk, 10000 - noBid, reason: '$where yesAsk = 1 - noBid');
  expect(noAsk, 10000 - yesBid, reason: '$where noAsk = 1 - yesBid');
  expect(yesBid, lessThanOrEqualTo(yesAsk), reason: where);

  final volume = _fixedCount(market['volume'], '$where volume');
  final volume24h = _fixedCount(market['volume24h'], '$where volume24h');
  expect(volume24h, lessThanOrEqualTo(volume), reason: '$where volume24h');
  _fixedCount(market['openInterest'], '$where openInterest');

  final open = _time(market['openTime'], '$where openTime');
  final close = _time(market['closeTime'], '$where closeTime');
  final expected = _time(
    market['expectedExpirationTime'],
    '$where expectedExpirationTime',
  );
  expect(open.isBefore(close), isTrue, reason: '$where open < close');
  expect(close.isAfter(expected), isFalse, reason: '$where close <= exp');
  expect(market['result'], isNull, reason: '$where is not settled');

  if (!detail) return;
  expect(market['eventSubtitle']! as String, startsWith('[Sample] '));
  expect(market['rulesPrimary']! as String, startsWith('[Sample rules] '));
  expect(market['rulesSecondary']! as String, startsWith('[Sample rules] '));
  final sources = _list(market['settlementSources'], '$where sources');
  expect(sources, isNotEmpty, reason: where);
  for (final source in sources) {
    _hasKeys(source, <String>{'name', 'url'}, '$where source');
    expect(source['name']! as String, startsWith('[Sample] '));
    final url = source['url'];
    if (url != null) expect(url as String, startsWith('https://example.com/'));
  }
  expect(market['canCloseEarly'], isA<bool>());
  final latest = _time(
    market['latestExpirationTime'],
    '$where latestExpirationTime',
  );
  expect(latest.isBefore(expected), isFalse, reason: '$where latest >= exp');
  expect(market['source'], 'kalshi');
}

/// Every (key, value) pair at any depth. Scalars inside a list carry the
/// list's key.
/// Every practice position field; those that do not apply to its status are
/// null.
const _positionFields = <String>{
  'ticker',
  'side',
  'contracts',
  'averagePrice',
  'currentPrice',
  'cost',
  'marketValue',
  'unrealizedPnl',
  'realizedPnl',
  'maxPayout',
  'status',
  'result',
  'payout',
  'openedAt',
};

void _checkPosition(_Json position) {
  final where = '${position['ticker']}';
  expect(position['ticker']! as String, startsWith('SAMPLE-'), reason: where);
  expect(position['side'], isIn(<String>['yes', 'no']), reason: where);
  _time(position['openedAt'], '$where openedAt');
  final contracts = _count(position['contracts'], where, min: 1);
  final average = _price(position['averagePrice'], '$where averagePrice');
  final cost = _cents(position['cost'], '$where cost');
  expect(cost, contracts * average, reason: where);
  expect(_cents(position['maxPayout'], where), contracts * 100);

  switch (position['status']) {
    case 'open':
      final current = _price(position['currentPrice'], '$where currentPrice');
      final value = _cents(position['marketValue'], '$where marketValue');
      expect(value, contracts * current, reason: where);
      expect(_cents(position['unrealizedPnl'], where), value - cost);
      for (final key in <String>['realizedPnl', 'result', 'payout']) {
        expect(position[key], isNull, reason: '$where $key');
      }
    case 'settled':
      expect(position['result'], isIn(<String>['yes', 'no']), reason: where);
      final won = position['result'] == position['side'];
      final payout = _cents(position['payout'], '$where payout');
      expect(payout, won ? contracts * 100 : 0, reason: where);
      expect(_cents(position['realizedPnl'], where), payout - cost);
      for (final key in <String>[
        'currentPrice',
        'marketValue',
        'unrealizedPnl',
      ]) {
        expect(position[key], isNull, reason: '$where $key');
      }
    default:
      fail('$where: unexpected status ${position['status']}');
  }
}

Iterable<(String, Object?)> _pairs(Object? json, [String key = '']) sync* {
  switch (json) {
    case final Map<String, Object?> map:
      for (final MapEntry(key: name, :value) in map.entries) {
        yield (name, value);
        yield* _pairs(value, name);
      }
    case final List<Object?> list:
      for (final item in list) {
        if (item is! Map && item is! List) yield (key, item);
        yield* _pairs(item, key);
      }
  }
}

Map<String, _Json> _allFixtures() => <String, _Json>{
  for (final entity in Directory(FixtureLoader.root).listSync(recursive: true))
    if (entity is File && entity.path.endsWith('.json'))
      entity.path: jsonDecode(entity.readAsStringSync()) as _Json,
};

void main() {
  group('auth', () {
    test('OTP request', () {
      expect(_read('auth/otp_request.json'), <String, Object?>{
        'resendAfterSeconds': 30,
      });
    });

    test('OTP verify and refresh parse as session tokens', () {
      final receivedAt = DateTime.utc(2026, 12, 11, 9);
      final cases = <String, (String, String)>{
        'auth/otp_verify.json': ('mock-access-token-1', 'mock-refresh-token-1'),
        'auth/refresh.json': ('mock-access-token-2', 'mock-refresh-token-2'),
      };

      for (final MapEntry(key: file, value: (access, refresh))
          in cases.entries) {
        final tokens = AuthTokens.fromJson(_read(file), receivedAt: receivedAt);

        expect(tokens.accessToken, access, reason: file);
        expect(tokens.refreshToken, refresh, reason: file);
        expect(
          tokens.accessTokenExpiresAt,
          receivedAt.add(const Duration(seconds: 900)),
        );
      }
      expect(_read('auth/otp_verify.json')['isNewUser'], isTrue);
      expect(_read('auth/refresh.json').containsKey('isNewUser'), isFalse);
    });
  });

  test('account', () {
    expect(_read('account/me.json'), <String, Object?>{
      'id': 'usr_sample_1',
      'displayName': 'Sample Trader',
      'email': 'sample.trader@example.com',
      'phone': null,
      'region': 'IN',
      'isPro': false,
      'disclosures': <String, Object?>{
        'currentVersion': '[TODO: legal version]',
        'acceptedVersion': null,
        'acceptedAt': null,
      },
      'createdAt': '2026-12-01T09:00:00Z',
    });
  });

  test('accepting the disclosures answers the current version', () {
    final me = _read('account/me.json')['disclosures']! as Map<String, Object?>;

    expect(_read('account/consents.json'), <String, Object?>{
      'disclosures': <String, Object?>{
        'currentVersion': me['currentVersion'],
        'acceptedVersion': me['currentVersion'],
        'acceptedAt': '2026-12-12T09:00:00Z',
      },
    });
  });

  test('config keeps real money off; Pro products are samples whose terms '
      'wait for counsel', () {
    expect(_read('config/config.json'), <String, Object?>{
      'featureFlags': <String, Object?>{'realMoneyTrading': false},
      'minAppVersion': '0.1.0',
      'attributionText': '[TODO: market data attribution copy]',
      'proProductIds': <Object?>['sample_pro_monthly', 'sample_pro_yearly'],
      'disclosures': <String, Object?>{
        'version': '[TODO: legal version]',
        'howContractsWork': '[TODO: legal copy: how contracts work]',
        'riskDisclosure': '[TODO: legal copy: risk disclosure]',
        'subscriptionTerms': '[TODO: legal copy: subscription terms]',
      },
    });
    final config = AppConfig.fromJson(_read('config/config.json'));
    expect(config.proProductIds, <String>[
      'sample_pro_monthly',
      'sample_pro_yearly',
    ]);
    expect(config.disclosures.subscriptionTerms, startsWith('[TODO: '));
    final me = Account.fromJson(_read('account/me.json'));
    expect(me.id, 'usr_sample_1');
    expect(me.displayName, 'Sample Trader');
    expect(me.isPro, isFalse);
  });

  test('the config disclosures are the version the account must accept', () {
    final config =
        _read('config/config.json')['disclosures']! as Map<String, Object?>;
    final me = _read('account/me.json')['disclosures']! as Map<String, Object?>;

    expect(config['version'], me['currentVersion']);
  });

  test('eligibility allows practice only', () {
    expect(_read('eligibility/check.json'), <String, Object?>{
      'practiceAllowed': true,
      'realMoneyAllowed': false,
      'region': 'IN',
      'reasons': <Object?>['real_money_not_available_in_region'],
      'minimumAge': 18,
    });
  });

  group('markets', () {
    final page1 = _read('markets/list.json');
    final page2 = _read('markets/list_page_2.json');
    // Read while the group is declared, so no expect() here.
    final listed = <_Json>[
      for (final page in <_Json>[page1, page2])
        for (final market in page['markets']! as List<Object?>)
          market! as _Json,
    ];

    test('two pages: three markets, then the last one', () {
      _hasKeys(page1, <String>{'markets', 'nextCursor'}, 'page 1');
      _hasKeys(page2, <String>{'markets', 'nextCursor'}, 'page 2');
      expect(_list(page1['markets'], 'page 1'), hasLength(3));
      expect(page1['nextCursor'], 'page_2');
      expect(_list(page2['markets'], 'page 2'), hasLength(1));
      expect(page2['nextCursor'], isNull);
    });

    test('exactly the four sample tickers, one per category', () {
      expect(listed.map((market) => market['ticker']), _tickers);
      expect(listed.map((market) => market['category']).toSet(), <String>{
        'economy',
        'crypto',
        'culture',
        'weather',
      });
    });

    test('every listed market has every BFF field, type and invariant', () {
      for (final market in listed) {
        _checkMarket(market, detail: false);
      }
    });

    test('each detail is its list entry plus the detail fields', () {
      for (final market in listed) {
        final detail = _read('markets/detail/${market['ticker']}.json');

        _checkMarket(detail, detail: true);
        expect(
          <String, Object?>{...detail}
            ..removeWhere((key, _) => _detailFields.contains(key)),
          market,
          reason: '${market['ticker']}',
        );
      }
    });

    test('the app reads every page and detail', () {
      final first = MarketPage.fromJson(page1);
      expect(first.markets, hasLength(3));
      expect(first.nextCursor, 'page_2');
      expect(MarketPage.fromJson(page2).hasMore, isFalse);
      expect(first.markets.first.chance, Price.parse('0.42', 'chance'));
      for (final market in listed) {
        final detail = MarketDetail.fromJson(
          _read('markets/detail/${market['ticker']}.json'),
        );
        expect(detail.market.ticker, market['ticker']);
        expect(detail.settlementSources, isNotEmpty);
      }
    });

    test('orderbook: bids only, best first, implied asks match', () {
      final book = _read('markets/orderbook.json');
      _hasKeys(book, <String>{
        'ticker',
        'yesBids',
        'noBids',
        'impliedYesAsk',
        'impliedNoAsk',
      }, 'orderbook');
      final market = _read('markets/detail/${book['ticker']}.json');

      final best = <String, int>{};
      for (final side in <String>['yes', 'no']) {
        final levels = _list(book['${side}Bids'], side);
        expect(levels, isNotEmpty);
        var previous = 10000;
        for (final level in levels) {
          _hasKeys(level, <String>{'price', 'quantity'}, side);
          final price = _marketPrice(level['price'], '$side price');
          _fixedCount(level['quantity'], '$side quantity', min: 1);
          expect(price, lessThan(previous), reason: '$side sorted');
          previous = price;
        }
        best[side] = _marketPrice(levels.first['price'], '$side best');
        expect(
          levels.first['price'],
          market['${side}Bid'],
          reason: '$side best bid',
        );
      }
      final yesAsk = _marketPrice(book['impliedYesAsk'], 'impliedYesAsk');
      final noAsk = _marketPrice(book['impliedNoAsk'], 'impliedNoAsk');
      expect(yesAsk, 10000 - best['no']!);
      expect(noAsk, 10000 - best['yes']!);
      expect(book['impliedYesAsk'], market['yesAsk']);
      expect(book['impliedNoAsk'], market['noAsk']);
    });

    test('candles: a day of hourly candles, ending at the market price', () {
      final chart = _read('markets/candles.json');
      _hasKeys(chart, <String>{
        'ticker',
        'range',
        'periodMinutes',
        'candles',
      }, 'candles');
      final market = _read('markets/detail/${chart['ticker']}.json');
      expect(chart['range'], isIn(<String>['1D', '1W', '1M', 'ALL']));
      expect(chart['periodMinutes'], 60);
      final candles = _list(chart['candles'], 'candles');
      expect(candles, hasLength(24));

      int? previous;
      for (final (index, candle) in candles.indexed) {
        final where = 'candle $index';
        _hasKeys(candle, <String>{
          'ts',
          'priceClose',
          'yesBidClose',
          'yesAskClose',
          'volume',
          'openInterest',
        }, where);
        final ts = _count(candle['ts'], '$where ts');
        if (previous != null) expect(ts - previous, 3600, reason: where);
        previous = ts;
        final bid = _marketPrice(candle['yesBidClose'], '$where bid');
        final ask = _marketPrice(candle['yesAskClose'], '$where ask');
        expect(bid, lessThanOrEqualTo(ask), reason: where);
        final volume = _fixedCount(candle['volume'], '$where volume');
        if (candle['priceClose'] == null) {
          expect(volume, 0, reason: '$where: no trade, no volume');
        } else {
          final close = _marketPrice(candle['priceClose'], '$where close');
          expect(close, inInclusiveRange(bid, ask), reason: where);
        }
        _fixedCount(candle['openInterest'], '$where openInterest');
      }
      expect(candles.first['priceClose'], market['previousPrice']);
      expect(candles.last['priceClose'], market['lastPrice']);
      expect(
        candles.where((candle) => candle['priceClose'] == null),
        hasLength(1),
        reason: 'one hour without a trade',
      );
      // The hour without a trade is drawn from its bid and ask.
      expect(CandleSeries.fromJson(chart).points, hasLength(24));
    });
  });

  group('practice', () {
    final position = _read('practice/position.json');
    final portfolio = _read('practice/portfolio.json');

    test('position: cost, value, profit and payout add up', () {
      _hasKeys(position, _positionFields, 'position');
      expect(position['status'], 'open');
      _checkPosition(position);
    });

    test('settled position: as the portfolio lists it', () {
      final settled = _read('practice/position_settled.json');
      _hasKeys(settled, _positionFields, 'position_settled');
      _checkPosition(settled);

      expect(
        _list(
          portfolio['positions'],
          'positions',
        ).where((item) => item['status'] == 'settled'),
        <_Json>[settled],
      );
      expect(PracticePosition.fromJson(settled).won, isTrue);
    });

    test('portfolio: balance, score and the value of its positions', () {
      _hasKeys(portfolio, <String>{
        'balance',
        'unit',
        'openPositionsValue',
        'forecastScore',
        'positions',
      }, 'portfolio');
      _cents(portfolio['balance'], 'balance');
      expect(portfolio['unit'], 'practice_points');

      final positions = _list(portfolio['positions'], 'positions');
      for (final item in positions) {
        _hasKeys(item, _positionFields, '${item['ticker']}');
        _checkPosition(item);
      }
      expect(positions.first, position);
      expect(positions.map((item) => item['status']).toSet(), <String>{
        'open',
        'settled',
      });
      expect(
        _cents(portfolio['openPositionsValue'], 'openPositionsValue'),
        positions
            .where((item) => item['status'] == 'open')
            .fold<int>(
              0,
              (sum, item) => sum + _cents(item['marketValue'], 'marketValue'),
            ),
      );
    });

    test('forecast score: the Brier score of the settled positions', () {
      final score = portfolio['forecastScore']! as _Json;
      _hasKeys(score, <String>{'brier', 'resolvedCount'}, 'forecastScore');
      final settled = _list(
        portfolio['positions'],
        'positions',
      ).where((item) => item['status'] == 'settled').toList();
      expect(_count(score['resolvedCount'], 'resolvedCount'), settled.length);
      // Each forecast is the side's average price as the chance of that side:
      // (1 − p)² when it won, p² when it lost. In ten-thousandths.
      final sum = settled.fold<int>(0, (total, item) {
        final p = _price(item['averagePrice'], 'averagePrice');
        final miss = item['result'] == item['side'] ? 100 - p : p;
        return total + miss * miss;
      });
      expect(_cents(score['brier'], 'brier') * 100, sum ~/ settled.length);
    });

    test('order filled: cost, payout and loss add up; no fee', () {
      final order = _read('practice/order_filled.json');
      _hasKeys(order, <String>{
        'orderId',
        'status',
        'ticker',
        'side',
        'contracts',
        'averagePrice',
        'cost',
        'fee',
        'maxPayout',
        'maxLoss',
        'filledAt',
      }, 'order');
      expect(order['orderId']! as String, startsWith('ord_'));
      expect(order['status'], 'filled');
      expect(order['side'], isIn(<String>['yes', 'no']));
      _time(order['filledAt'], 'filledAt');
      final contracts = _count(order['contracts'], 'contracts', min: 1);
      final cost = _cents(order['cost'], 'cost');
      final fee = _cents(order['fee'], 'fee');

      expect(fee, 0);
      expect(cost, contracts * _price(order['averagePrice'], 'averagePrice'));
      expect(_cents(order['maxPayout'], 'maxPayout'), contracts * 100);
      expect(_cents(order['maxLoss'], 'maxLoss'), cost + fee);
    });

    test('position closed: proceeds and profit add up; no fee', () {
      final closed = _read('practice/position_closed.json');
      _hasKeys(closed, <String>{
        'ticker',
        'side',
        'contracts',
        'exitPrice',
        'proceeds',
        'realizedPnl',
        'fee',
        'closedAt',
      }, 'closed');
      final contracts = _count(closed['contracts'], 'contracts', min: 1);
      final proceeds = _cents(closed['proceeds'], 'proceeds');
      final fee = _cents(closed['fee'], 'fee');

      expect(fee, 0);
      expect(
        proceeds,
        contracts * _price(closed['exitPrice'], 'exitPrice') - fee,
      );
      // It closes the sample position.
      expect(closed['ticker'], position['ticker']);
      expect(closed['contracts'], position['contracts']);
      expect(
        _cents(closed['realizedPnl'], 'realizedPnl'),
        proceeds - _cents(position['cost'], 'cost'),
      );
      expect(
        _time(
          closed['closedAt'],
          'closedAt',
        ).isAfter(_time(position['openedAt'], 'openedAt')),
        isTrue,
      );
    });

    test('activity: newest first, every type, amounts add up', () {
      final activity = _read('practice/activity.json');
      _hasKeys(activity, <String>{'items', 'cursor'}, 'activity');
      expect(activity['cursor'], isNull);
      final items = _list(activity['items'], 'items');

      expect(items.map((item) => item['type']).toSet(), <String>{
        'buy',
        'sell',
        'payout',
        'grant',
      });
      DateTime? previous;
      var balance = 0;
      for (final item in items) {
        final where = '${item['id']}';
        _hasKeys(item, <String>{
          'id',
          'type',
          'ticker',
          'side',
          'contracts',
          'price',
          'amount',
          'occurredAt',
        }, where);
        expect(item['id']! as String, startsWith('act_'));
        final amount = _cents(item['amount'], '$where amount');
        balance += amount;
        final at = _time(item['occurredAt'], where);
        if (previous != null) expect(at.isBefore(previous), isTrue);
        previous = at;
        if (item['type'] == 'grant') {
          for (final key in <String>['ticker', 'side', 'contracts', 'price']) {
            expect(item[key], isNull, reason: '$where $key');
          }
          expect(amount, greaterThan(0), reason: where);
          continue;
        }
        expect(item['side'], isIn(<String>['yes', 'no']));
        final contracts = _count(item['contracts'], where, min: 1);
        final price = _cents(item['price'], '$where price');
        expect(price, inInclusiveRange(1, 100), reason: where);
        if (item['type'] == 'payout') expect(price, 100, reason: where);
        final value = contracts * price;
        expect(amount, item['type'] == 'buy' ? -value : value, reason: where);
      }
      expect(items.last['type'], 'grant', reason: 'the first entry');
      expect(balance, _cents(portfolio['balance'], 'balance'));
    });

    test('every practice market has a detail, so the app shows its title; '
        'the settled one resolved as its position says', () {
      final positions = _list(portfolio['positions'], 'positions');
      final items = _list(_read('practice/activity.json')['items'], 'items');
      final tickers = <String>{
        for (final item in <_Json>[...positions, ...items])
          if (item['ticker'] case final String ticker) ticker,
      };
      expect(tickers, hasLength(3));
      for (final ticker in tickers) {
        final json = _read('markets/detail/$ticker.json');
        _hasKeys(json, <String>{..._summaryFields, ..._detailFields}, ticker);
        expect(json['title']! as String, startsWith('[Sample] '));
        expect(MarketDetail.fromJson(json).market.ticker, ticker);
      }

      final settled = positions.singleWhere(
        (item) => item['status'] == 'settled',
      );
      final market = _read('markets/detail/${settled['ticker']}.json');
      expect(_tickers, isNot(contains(settled['ticker'])), reason: 'unlisted');
      expect(market['status'], 'settled');
      expect(market['result'], settled['result']);
      final bought = _time(settled['openedAt'], 'openedAt');
      expect(
        _time(market['openTime'], 'openTime').isBefore(bought),
        isTrue,
        reason: 'bought while open',
      );
      expect(
        _time(market['closeTime'], 'closeTime').isAfter(bought),
        isTrue,
        reason: 'bought while open',
      );
      for (final key in <String>['yesBid', 'yesAsk', 'noBid', 'noAsk']) {
        expect(market[key], isNull, reason: 'a settled market has no book');
      }
    });

    test('the app reads every practice fixture', () {
      final read = Portfolio.fromJson(portfolio);
      expect(read.balance, Points.parse('9979.60', 'balance'));
      expect(read.openPositions.single.ticker, position['ticker']);
      expect(read.settledPositions.single.won, isTrue);
      expect(read.forecastScore.brier?.display, '0.16');
      expect(PracticePosition.fromJson(position).isOpen, isTrue);
      expect(
        OrderFill.fromJson(_read('practice/order_filled.json')).contracts,
        100,
      );
      expect(
        ClosedPosition.fromJson(_read('practice/position_closed.json'))
            .realizedPnl,
        Points.whole(1),
      );
      final page = ActivityPage.fromJson(_read('practice/activity.json'));
      expect(page.items, hasLength(6));
      expect(page.items.last.type, ActivityType.grant);
      expect(page.hasMore, isFalse);
      final book = Orderbook.fromJson(_read('markets/orderbook.json'));
      expect(book.askFor(MarketSide.yes), Price.parse('0.43', 'ask'));
      expect(book.yesBids, hasLength(3));
    });
  });

  group('engagement', () {
    test('alerts: standard ones on listed markets, so titles show', () {
      final alerts = Alert.listFromJson(_read('alerts/list.json'));
      expect(alerts, hasLength(2));
      for (final alert in alerts) {
        expect(alert.type.isCustom, isFalse);
        expect(_tickers, contains(alert.ticker));
      }
      expect(alerts.map((alert) => alert.id).toSet(), hasLength(2));
      final created = Alert.fromJson(_read('alerts/created.json'));
      expect(created.type, AlertType.result);
      expect(alerts.map((alert) => alert.id), isNot(contains(created.id)));
    });

    test('AI brief: https sample sources and the disclaimer to come', () {
      final brief = AiBrief.fromJson(_read('ai_brief/brief.json'));
      expect(_tickers, contains(brief.ticker));
      expect(brief.summary, startsWith('[Sample] '));
      expect(brief.disclaimer, startsWith('[TODO: legal copy: '));
      expect(brief.keyDates, hasLength(2));
      expect(brief.sources.map((source) => source.host), <String>[
        'example.com',
        'example.org',
      ]);
    });

    test('referrals: the friends who joined are on the board', () {
      final summary = ReferralSummary.fromJson(_read('referrals/summary.json'));
      final board = Leaderboard.fromJson(_read('referrals/leaderboard.json'));
      expect(summary.code, 'SAMPLE7');
      expect(summary.rewardNote, isNull);
      final friends = board.entries.where((entry) => !entry.isYou);
      expect(friends, hasLength(summary.joinedCount));
      expect(board.isAlone, isFalse);
    });

    test("the user's row is their name and portfolio score", () {
      final board = Leaderboard.fromJson(_read('referrals/leaderboard.json'));
      final you = board.entries.singleWhere((entry) => entry.isYou);
      final me = Account.fromJson(_read('account/me.json'));
      final score = Portfolio.fromJson(_read('practice/portfolio.json'))
          .forecastScore;
      expect(you.displayName, me.displayName);
      expect(you.brier, score.brier);
      expect(you.resolvedCount, score.resolvedCount);
      expect(board.entries.last.rank, isNull);
    });

    test('limits: reminders off, three options', () {
      final limits = Limits.fromJson(_read('limits/limits.json'));
      expect(limits.sessionReminderMinutes, isNull);
      expect(limits.reminderOptions, <int>[15, 30, 60]);
    });
  });

  group('every fixture', () {
    final fixtures = _allFixtures();

    test('there are twenty-eight', () {
      expect(fixtures, hasLength(28));
    });

    test('keys are camelCase', () {
      for (final MapEntry(key: file, value: json) in fixtures.entries) {
        for (final (key, _) in _pairs(json)) {
          if (key.isEmpty) continue;
          expect(_camelCase.hasMatch(key), isTrue, reason: '$file: $key');
        }
      }
    });

    test('no floats: prices and amounts are decimal strings', () {
      for (final MapEntry(key: file, value: json) in fixtures.entries) {
        for (final (key, value) in _pairs(json)) {
          if (value is num) expect(value, isA<int>(), reason: '$file: $key');
        }
      }
    });

    test('timestamps are ISO-8601 UTC', () {
      for (final MapEntry(key: file, value: json) in fixtures.entries) {
        for (final (key, value) in _pairs(json)) {
          final isTime =
              key.endsWith('At') || key.endsWith('Time') || key == 'start';
          if (isTime && value != null) _time(value, '$file: $key');
        }
      }
    });

    test('enums are lower_snake strings', () {
      const enums = <String>{
        'status',
        'side',
        'type',
        'category',
        'unit',
        'reasons',
      };
      for (final MapEntry(key: file, value: json) in fixtures.entries) {
        for (final (key, value) in _pairs(json)) {
          if (!enums.contains(key) || value is List || value == null) {
            continue;
          }
          expect(value, isA<String>(), reason: '$file: $key');
          expect(
            _lowerSnake.hasMatch(value as String),
            isTrue,
            reason: '$file: $key = $value',
          );
        }
      }
    });

    test('obviously sample data: tickers, titles, rules, sources, TODOs', () {
      const prefixes = <String, String>{
        'ticker': 'SAMPLE-',
        'eventTicker': 'SAMPLE-',
        'seriesTicker': 'SAMPLE-',
        'title': '[Sample] ',
        'subtitle': '[Sample] ',
        'eventTitle': '[Sample] ',
        'eventSubtitle': '[Sample] ',
        'yesSubTitle': '[Sample] ',
        'noSubTitle': '[Sample] ',
        'rulesPrimary': '[Sample rules] ',
        'rulesSecondary': '[Sample rules] ',
        'resolutionSource': '[Sample] ',
        'attributionText': '[TODO: ',
        'currentVersion': '[TODO: ',
      };
      for (final MapEntry(key: file, value: json) in fixtures.entries) {
        for (final (key, value) in _pairs(json)) {
          final prefix = prefixes[key];
          if (prefix == null || value == null) continue;
          expect(value, isA<String>(), reason: '$file: $key');
          expect(value as String, startsWith(prefix), reason: '$file: $key');
        }
      }
    });

    test('emails only at example.com; no phone-like numbers', () {
      for (final MapEntry(key: file, value: json) in fixtures.entries) {
        for (final (key, value) in _pairs(json)) {
          if (value is! String && value is! num) continue;
          // Candle times are epoch seconds, not phone numbers.
          if (key == 'ts') continue;
          final text = '$value';
          for (final email in _email.allMatches(text)) {
            expect(email[0], endsWith('@example.com'), reason: '$file: $key');
          }
          expect(
            Redactor.phonePattern.hasMatch(text),
            isFalse,
            reason: '$file: $key = $text',
          );
        }
      }
    });

    test('tokens are visibly fake; fees are zero', () {
      for (final MapEntry(key: file, value: json) in fixtures.entries) {
        for (final (key, value) in _pairs(json)) {
          if (key.endsWith('Token')) {
            expect(value! as String, startsWith('mock-'), reason: file);
          }
          if (key == 'fee') expect(value, '0.00', reason: file);
        }
      }
    });
  });
}

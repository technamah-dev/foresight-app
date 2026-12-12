import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/points.dart';
import 'package:foresight/data/models/practice.dart';
import 'package:foresight/data/models/price.dart';

typedef _Json = Map<String, Object?>;

_Json _fill() => <String, Object?>{
  'orderId': 'ord_1',
  'status': 'filled',
  'ticker': 'SAMPLE-CPI-27JAN',
  'side': 'yes',
  'contracts': 100,
  'averagePrice': '0.42',
  'cost': '42.00',
  'fee': '0.00',
  'maxPayout': '100.00',
  'maxLoss': '42.00',
  'filledAt': '2026-12-09T15:20:00Z',
};

_Json _open() => <String, Object?>{
  'ticker': 'SAMPLE-CPI-27JAN',
  'side': 'yes',
  'contracts': 100,
  'averagePrice': '0.42',
  'currentPrice': '0.43',
  'cost': '42.00',
  'marketValue': '43.00',
  'unrealizedPnl': '1.00',
  'realizedPnl': null,
  'maxPayout': '100.00',
  'status': 'open',
  'result': null,
  'payout': null,
  'openedAt': '2026-12-09T15:20:00Z',
};

_Json _settled() => <String, Object?>{
  ..._open(),
  'ticker': 'SAMPLE-GDP-26Q3',
  'side': 'no',
  'contracts': 50,
  'currentPrice': null,
  'marketValue': null,
  'unrealizedPnl': null,
  'realizedPnl': '-21.00',
  'status': 'settled',
  'result': 'yes',
  'payout': '0.00',
};

_Json _closed() => <String, Object?>{
  'ticker': 'SAMPLE-CPI-27JAN',
  'side': 'yes',
  'contracts': 100,
  'exitPrice': '0.43',
  'proceeds': '43.00',
  'realizedPnl': '1.00',
  'fee': '0.00',
  'closedAt': '2026-12-11T10:05:00Z',
};

_Json _portfolio() => <String, Object?>{
  'balance': '9979.60',
  'unit': 'practice_points',
  'openPositionsValue': '43.00',
  'forecastScore': <String, Object?>{'brier': '0.1625', 'resolvedCount': 2},
  'positions': <Object?>[_open(), _settled()],
};

_Json _item(String type) => <String, Object?>{
  'id': 'act_1',
  'type': type,
  'ticker': 'SAMPLE-CPI-27JAN',
  'side': 'no',
  'contracts': 40,
  'price': '0.70',
  'amount': '-28.00',
  'occurredAt': '2026-12-06T11:00:00+05:30',
};

Matcher _namesOnly(String field) => throwsA(
  isA<FormatException>()
      .having((e) => e.message, 'message', contains(field))
      .having((e) => e.message, 'no values', isNot(contains('SAMPLE'))),
);

/// Each case changes a valid [base] and expects a [FormatException] naming
/// the field.
void _rejects(
  String model,
  _Json Function() base,
  Object? Function(Object?) parse,
  Map<String, (void Function(_Json), String)> cases,
) {
  for (final MapEntry(key: name, value: (change, field)) in cases.entries) {
    test('$model rejects $name', () {
      final json = base();
      change(json);
      expect(() => parse(json), _namesOnly(field));
    });
  }
  test('$model rejects a non-object', () {
    expect(() => parse(<Object?>[]), throwsFormatException);
  });
}

void main() {
  group('MarketSide.fromJson', () {
    test('reads yes and no, and writes them back', () {
      expect(MarketSide.fromJson('yes', 'side'), MarketSide.yes);
      expect(MarketSide.fromJson('no', 'side'), MarketSide.no);
      expect(MarketSide.no.apiValue, 'no');
    });

    for (final raw in <Object?>[null, 'YES', 'maybe', 1]) {
      test('rejects $raw', () {
        expect(() => MarketSide.fromJson(raw, 'result'), _namesOnly('result'));
      });
    }
  });

  group('OrderRequest', () {
    test('is the API body, amount with two places', () {
      expect(
        OrderRequest(
          ticker: 'SAMPLE-CPI-27JAN',
          side: MarketSide.no,
          amount: Points.whole(25),
        ).toJson(),
        <String, Object?>{
          'ticker': 'SAMPLE-CPI-27JAN',
          'side': 'no',
          'amount': '25.00',
        },
      );
    });
  });

  group('OrderEstimate', () {
    test('whole contracts the amount covers at the ask', () {
      final estimate = OrderEstimate.of(Points.whole(25), Price(4300));

      expect(estimate.contracts, 58);
      expect(estimate.cost, Points(2494));
      expect(estimate.maxPayout, Points.whole(58));
      expect(estimate.maxLoss, estimate.cost);
      expect(estimate.fee, Points.zero);
    });

    test('an exact fit buys every contract', () {
      final estimate = OrderEstimate.of(Points.whole(42), Price(4200));

      expect(estimate.contracts, 100);
      expect(estimate.cost, Points.whole(42));
    });

    test('a four-place ask rounds the cost up, never above the amount', () {
      final estimate = OrderEstimate.of(Points(125), Price(4150));

      expect(estimate.contracts, 3);
      // 3 × 0.4150 = 1.2450, shown as 1.25.
      expect(estimate.cost, Points(125));
      for (var hundredths = 0; hundredths < 2000; hundredths += 7) {
        final amount = Points(hundredths);
        expect(
          OrderEstimate.of(amount, Price(3333)).cost <= amount,
          isTrue,
          reason: '$hundredths',
        );
      }
    });

    test('too little for one contract is zero contracts', () {
      final estimate = OrderEstimate.of(Points(42), Price(4300));

      expect(estimate.contracts, 0);
      expect(estimate.cost, Points.zero);
      expect(estimate.maxPayout, Points.zero);
    });

    test('a zero ask buys nothing', () {
      expect(OrderEstimate.of(Points.whole(10), Price.zero).contracts, 0);
    });

    test('the largest amount stays exact; beyond it is an error', () {
      expect(
        OrderEstimate.of(OrderEstimate.maxAmount, Price(1)).contracts,
        OrderEstimate.maxAmount.hundredths * 100,
      );
      expect(
        () =>
            OrderEstimate.of(OrderEstimate.maxAmount + Points(1), Price(4300)),
        throwsRangeError,
      );
      expect(() => OrderEstimate.of(Points(-1), Price(4300)), throwsRangeError);
    });
  });

  group('OrderFill', () {
    test('reads every field', () {
      final fill = OrderFill.fromJson(_fill());

      expect(fill.orderId, 'ord_1');
      expect(fill.ticker, 'SAMPLE-CPI-27JAN');
      expect(fill.side, MarketSide.yes);
      expect(fill.contracts, 100);
      expect(fill.averagePrice, Price(4200));
      expect(fill.cost, Points.whole(42));
      expect(fill.fee, Points.zero);
      expect(fill.maxPayout, Points.whole(100));
      expect(fill.maxLoss, Points.whole(42));
      expect(fill.filledAt, DateTime.utc(2026, 12, 9, 15, 20));
      expect(fill.filledAt.isUtc, isTrue);
    });

    _rejects('a fill', _fill, OrderFill.fromJson, {
      'a status other than filled': (
        (json) => json['status'] = 'pending',
        'status',
      ),
      'no orderId': ((json) => json.remove('orderId'), 'orderId'),
      'a bad ticker': ((json) => json['ticker'] = '../x', 'ticker'),
      'an unknown side': ((json) => json['side'] = 'maybe', 'side'),
      'zero contracts': ((json) => json['contracts'] = 0, 'contracts'),
      'fractional contracts': ((json) => json['contracts'] = 1.5, 'contracts'),
      'a float cost': ((json) => json['cost'] = 42.0, 'cost'),
      'three decimal places': ((json) => json['fee'] = '0.001', 'fee'),
      'no max payout': ((json) => json.remove('maxPayout'), 'maxPayout'),
      'no max loss': ((json) => json['maxLoss'] = null, 'maxLoss'),
      'a price above 1': ((json) => json['averagePrice'] = '1.01', 'Price'),
      'no time': ((json) => json.remove('filledAt'), 'filledAt'),
      'a bad time': ((json) => json['filledAt'] = 'soon', 'filledAt'),
    });
  });

  group('PracticePosition', () {
    test('an open position has a price, value and unrealized P/L', () {
      final position = PracticePosition.fromJson(_open());

      expect(position.status, PositionStatus.open);
      expect(position.isOpen, isTrue);
      expect(position.isSettled, isFalse);
      expect(position.side, MarketSide.yes);
      expect(position.contracts, 100);
      expect(position.averagePrice, Price(4200));
      expect(position.currentPrice, Price(4300));
      expect(position.cost, Points.whole(42));
      expect(position.marketValue, Points.whole(43));
      expect(position.unrealizedPnl, Points.whole(1));
      expect(position.maxPayout, Points.whole(100));
      expect(position.realizedPnl, isNull);
      expect(position.result, isNull);
      expect(position.payout, isNull);
      expect(position.won, isFalse);
      expect(position.openedAt, DateTime.utc(2026, 12, 9, 15, 20));
    });

    test('a settled position has the result, payout and realized P/L', () {
      final position = PracticePosition.fromJson(_settled());

      expect(position.isSettled, isTrue);
      expect(position.isOpen, isFalse);
      expect(position.result, MarketSide.yes);
      expect(position.won, isFalse);
      expect(position.payout, Points.zero);
      expect(position.realizedPnl, Points(-2100));
      expect(position.currentPrice, isNull);
      expect(position.marketValue, isNull);
      expect(position.unrealizedPnl, isNull);
    });

    test('a closed position has the realized P/L only', () {
      final position = PracticePosition.fromJson(
        _settled()
          ..['status'] = 'closed'
          ..remove('result')
          ..remove('payout'),
      );

      expect(position.status, PositionStatus.closed);
      expect(position.realizedPnl, Points(-2100));
      expect(position.result, isNull);
      expect(position.payout, isNull);
    });

    test('fields for another status are ignored', () {
      final position = PracticePosition.fromJson(
        _open()
          ..['realizedPnl'] = '5.00'
          ..['result'] = 'yes',
      );

      expect(position.realizedPnl, isNull);
      expect(position.result, isNull);
    });

    _rejects('an open position', _open, PracticePosition.fromJson, {
      'an unknown status': ((json) => json['status'] = 'pending', 'status'),
      'no status': ((json) => json.remove('status'), 'status'),
      'no current price': (
        (json) => json['currentPrice'] = null,
        'currentPrice',
      ),
      'no market value': ((json) => json.remove('marketValue'), 'marketValue'),
      'no unrealized P/L': (
        (json) => json['unrealizedPnl'] = null,
        'unrealizedPnl',
      ),
      'a negative contract count': (
        (json) => json['contracts'] = -1,
        'contracts',
      ),
      'no opened time': ((json) => json.remove('openedAt'), 'openedAt'),
    });

    _rejects('a settled position', _settled, PracticePosition.fromJson, {
      'no result': ((json) => json['result'] = null, 'result'),
      'an unknown result': ((json) => json['result'] = 'void', 'result'),
      'no payout': ((json) => json.remove('payout'), 'payout'),
      'no realized P/L': ((json) => json['realizedPnl'] = null, 'realizedPnl'),
    });
  });

  group('ClosedPosition', () {
    test('reads every field', () {
      final closed = ClosedPosition.fromJson(_closed());

      expect(closed.ticker, 'SAMPLE-CPI-27JAN');
      expect(closed.side, MarketSide.yes);
      expect(closed.contracts, 100);
      expect(closed.exitPrice, Price(4300));
      expect(closed.proceeds, Points.whole(43));
      expect(closed.realizedPnl, Points.whole(1));
      expect(closed.fee, Points.zero);
      expect(closed.closedAt, DateTime.utc(2026, 12, 11, 10, 5));
    });

    _rejects('a closed position', _closed, ClosedPosition.fromJson, {
      'no exit price': ((json) => json.remove('exitPrice'), 'exitPrice'),
      'no proceeds': ((json) => json['proceeds'] = null, 'proceeds'),
      'a bad ticker': ((json) => json['ticker'] = '', 'ticker'),
      'no close time': ((json) => json.remove('closedAt'), 'closedAt'),
    });
  });

  group('ForecastScore and Brier', () {
    test('reads the score and shows it with two places', () {
      final score = ForecastScore.fromJson(<String, Object?>{
        'brier': '0.1625',
        'resolvedCount': 2,
      });

      expect(score.hasScore, isTrue);
      expect(score.resolvedCount, 2);
      expect(score.brier?.tenThousandths, 1625);
      expect(score.brier?.display, '0.16');
      expect(Brier.parse('0.165', 'brier').display, '0.17');
      expect(Brier.parse('0', 'brier').display, '0.00');
      expect(Brier.parse('1', 'brier').display, '1.00');
      expect(Brier.parse('0.0049', 'brier').display, '0.00');
    });

    test('no score before the first resolved forecast (S4-3)', () {
      for (final brier in <Object?>[null, '0.00', '0.25']) {
        final score = ForecastScore.fromJson(<String, Object?>{
          'brier': brier,
          'resolvedCount': 0,
        });
        expect(score.hasScore, isFalse, reason: '$brier');
        expect(score.brier, isNull);
      }
    });

    test('a resolved count without a score has no score yet', () {
      expect(
        ForecastScore.fromJson(<String, Object?>{
          'brier': null,
          'resolvedCount': 3,
        }).hasScore,
        isFalse,
      );
    });

    final bad = <String, (_Json, String)>{
      'a negative count': (
        <String, Object?>{'brier': null, 'resolvedCount': -1},
        'resolvedCount',
      ),
      'no count': (<String, Object?>{'brier': '0.10'}, 'resolvedCount'),
      'a float score': (
        <String, Object?>{'brier': 0.1, 'resolvedCount': 1},
        'brier',
      ),
      'a score above 1': (
        <String, Object?>{'brier': '1.5', 'resolvedCount': 1},
        'brier',
      ),
      'a negative score': (
        <String, Object?>{'brier': '-0.1', 'resolvedCount': 1},
        'brier',
      ),
    };
    for (final MapEntry(key: name, value: (json, field)) in bad.entries) {
      test('rejects $name', () {
        expect(() => ForecastScore.fromJson(json), _namesOnly(field));
      });
    }
  });

  group('Portfolio', () {
    test('reads the balance, score and both kinds of position', () {
      final portfolio = Portfolio.fromJson(_portfolio());

      expect(portfolio.balance, Points(997960));
      expect(portfolio.openPositionsValue, Points.whole(43));
      expect(portfolio.forecastScore.resolvedCount, 2);
      expect(portfolio.positions, hasLength(2));
      expect(portfolio.openPositions.single.ticker, 'SAMPLE-CPI-27JAN');
      expect(portfolio.settledPositions.single.ticker, 'SAMPLE-GDP-26Q3');
      expect(
        () => portfolio.positions.add(portfolio.positions.first),
        throwsUnsupportedError,
      );
    });

    test('an empty portfolio', () {
      final portfolio = Portfolio.fromJson(
        _portfolio()
          ..['positions'] = <Object?>[]
          ..['openPositionsValue'] = '0.00',
      );

      expect(portfolio.openPositions, isEmpty);
      expect(portfolio.settledPositions, isEmpty);
    });

    _rejects('a portfolio', _portfolio, Portfolio.fromJson, {
      'a unit other than practice points': (
        (json) => json['unit'] = 'usd',
        'unit',
      ),
      'no unit': ((json) => json.remove('unit'), 'unit'),
      'no balance': ((json) => json.remove('balance'), 'balance'),
      'a float balance': ((json) => json['balance'] = 9979.6, 'balance'),
      'no score': ((json) => json.remove('forecastScore'), 'forecastScore'),
      'positions not a list': ((json) => json['positions'] = null, 'positions'),
      'a bad position': (
        (json) => json['positions'] = <Object?>[_open()..['side'] = 'up'],
        'side',
      ),
    });
  });

  group('ActivityItem and ActivityPage', () {
    test('a trade carries the market fields', () {
      for (final type in <String>['buy', 'sell', 'payout']) {
        final item = ActivityItem.fromJson(_item(type));

        expect(item.type.name, type);
        expect(item.id, 'act_1');
        expect(item.ticker, 'SAMPLE-CPI-27JAN');
        expect(item.side, MarketSide.no);
        expect(item.contracts, 40);
        expect(item.price, Price(7000));
        expect(item.amount, Points.whole(-28));
        expect(item.occurredAt, DateTime.utc(2026, 12, 6, 5, 30));
      }
    });

    test('a grant has no market fields; any sent are ignored', () {
      final item = ActivityItem.fromJson(
        _item('grant')..['amount'] = '10000.00',
      );

      expect(item.type, ActivityType.grant);
      expect(item.amount, Points.whole(10000));
      expect(item.ticker, isNull);
      expect(item.side, isNull);
      expect(item.contracts, isNull);
      expect(item.price, isNull);
      expect(
        ActivityItem.fromJson(<String, Object?>{
          'id': 'act_0',
          'type': 'grant',
          'amount': '10000.00',
          'occurredAt': '2026-11-15T09:00:00Z',
        }).ticker,
        isNull,
      );
    });

    _rejects('an activity item', () => _item('buy'), ActivityItem.fromJson, {
      'an unknown type': ((json) => json['type'] = 'deposit', 'type'),
      'no type': ((json) => json.remove('type'), 'type'),
      'no id': ((json) => json.remove('id'), 'id'),
      'no amount': ((json) => json['amount'] = null, 'amount'),
      'a trade without a ticker': ((json) => json.remove('ticker'), 'ticker'),
      'a trade without a side': ((json) => json['side'] = null, 'side'),
      'a trade without contracts': (
        (json) => json.remove('contracts'),
        'contracts',
      ),
      'a trade without a price': ((json) => json['price'] = null, 'price'),
      'no time': ((json) => json.remove('occurredAt'), 'occurredAt'),
    });

    test('a page keeps its order and its cursor', () {
      final page = ActivityPage.fromJson(<String, Object?>{
        'items': <Object?>[_item('sell'), _item('buy')],
        'cursor': 'next_1',
      });

      expect(page.items.map((item) => item.type), <ActivityType>[
        ActivityType.sell,
        ActivityType.buy,
      ]);
      expect(page.cursor, 'next_1');
      expect(page.hasMore, isTrue);
      expect(page.items.clear, throwsUnsupportedError);
    });

    test('the last page has no cursor; an empty one counts as none', () {
      for (final cursor in <String?>[null, '']) {
        final page = ActivityPage.fromJson(<String, Object?>{
          'items': <Object?>[],
          'cursor': cursor,
        });
        expect(page.cursor, isNull);
        expect(page.hasMore, isFalse);
      }
    });

    test('a page rejects malformed items and cursors', () {
      expect(
        () => ActivityPage.fromJson(<String, Object?>{'items': 'x'}),
        _namesOnly('items'),
      );
      expect(
        () => ActivityPage.fromJson(<String, Object?>{
          'items': <Object?>[],
          'cursor': 3,
        }),
        _namesOnly('cursor'),
      );
      expect(() => ActivityPage.fromJson(null), throwsFormatException);
    });
  });
}

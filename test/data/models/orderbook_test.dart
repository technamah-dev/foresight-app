import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/orderbook.dart';
import 'package:foresight/data/models/price.dart';

Map<String, Object?> _book() => <String, Object?>{
  'ticker': 'SAMPLE-CPI-27JAN',
  'yesBids': <Object?>[
    <String, Object?>{'price': '0.4100', 'quantity': '120.00'},
    <String, Object?>{'price': '0.4000', 'quantity': '300.00'},
  ],
  'noBids': <Object?>[
    <String, Object?>{'price': '0.5700', 'quantity': '80.00'},
  ],
  'impliedYesAsk': '0.4300',
  'impliedNoAsk': '0.5900',
};

Matcher _namesOnly(String field) => throwsA(
  isA<FormatException>().having((e) => e.message, 'message', contains(field)),
);

void main() {
  test('reads the levels, best first, and the implied asks', () {
    final book = Orderbook.fromJson(_book());

    expect(book.ticker, 'SAMPLE-CPI-27JAN');
    expect(book.yesBids.map((level) => level.price), <Price>[
      Price(4100),
      Price(4000),
    ]);
    expect(book.yesBids.first.quantity.whole, 120);
    expect(book.noBids.single.price, Price(5700));
    expect(book.askFor(MarketSide.yes), Price(4300));
    expect(book.askFor(MarketSide.no), Price(5900));
    expect(() => book.yesBids.add(book.noBids.first), throwsUnsupportedError);
  });

  test('a side without bids leaves the other ask null', () {
    final book = Orderbook.fromJson(
      _book()
        ..['noBids'] = null
        ..['impliedYesAsk'] = null,
    );

    expect(book.noBids, isEmpty);
    expect(book.askFor(MarketSide.yes), isNull);
    expect(book.askFor(MarketSide.no), Price(5900));
  });

  final malformed = <String, (void Function(Map<String, Object?>), String)>{
    'not an object': ((_) {}, 'orderbook'),
    'a bad ticker': ((json) => json['ticker'] = 'bad ticker', 'ticker'),
    'no ticker': ((json) => json.remove('ticker'), 'ticker'),
    'bids not a list': ((json) => json['yesBids'] = 'x', 'yesBids'),
    'a level not an object': (
      (json) => json['noBids'] = <Object?>['x'],
      'noBids',
    ),
    'a level without a price': (
      (json) => json['yesBids'] = <Object?>[
        <String, Object?>{'quantity': '1.00'},
      ],
      'yesBids price',
    ),
    'a level without a quantity': (
      (json) => json['yesBids'] = <Object?>[
        <String, Object?>{'price': '0.4100'},
      ],
      'yesBids quantity',
    ),
    'a price above 1': ((json) => json['impliedNoAsk'] = '1.0100', 'NoAsk'),
    'a number for a price': ((json) => json['impliedYesAsk'] = 0.43, 'YesAsk'),
  };
  for (final MapEntry(key: name, value: (change, field)) in malformed.entries) {
    test('rejects $name, naming only the field', () {
      final json = _book();
      change(json);
      expect(
        () => Orderbook.fromJson(name == 'not an object' ? 'x' : json),
        _namesOnly(field),
      );
    });
  }
}

import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/orderbook.dart';
import 'package:foresight/data/models/price.dart';

Map<String, Object?> _book() => <String, Object?>{
  'ticker': 'SAMPLE-CPI-27JAN',
  'impliedYesAsk': '0.4300',
  'impliedNoAsk': '0.5900',
};

Matcher _namesOnly(String field) => throwsA(
  isA<FormatException>().having((e) => e.message, 'message', contains(field)),
);

void main() {
  test('reads the ticker and the implied asks', () {
    final book = Orderbook.fromJson(_book());

    expect(book.ticker, 'SAMPLE-CPI-27JAN');
    expect(book.askFor(MarketSide.yes), Price(4300));
    expect(book.askFor(MarketSide.no), Price(5900));
  });

  test('bid levels from an older server are ignored', () {
    final book = Orderbook.fromJson(
      _book()
        ..['yesBids'] = <Object?>[
          <String, Object?>{'price': '0.4100', 'quantity': '120.00'},
        ],
    );

    expect(book.askFor(MarketSide.yes), Price(4300));
  });

  test('a side no one sells has no ask', () {
    final book = Orderbook.fromJson(_book()..['impliedYesAsk'] = null);

    expect(book.askFor(MarketSide.yes), isNull);
    expect(book.askFor(MarketSide.no), Price(5900));
  });

  final malformed = <String, (void Function(Map<String, Object?>), String)>{
    'not an object': ((_) {}, 'orderbook'),
    'a bad ticker': ((json) => json['ticker'] = 'bad ticker', 'ticker'),
    'no ticker': ((json) => json.remove('ticker'), 'ticker'),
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

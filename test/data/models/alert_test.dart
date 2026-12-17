import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/data/models/alert.dart';
import 'package:foresight/data/models/price.dart';

Map<String, Object?> _json({
  Object? id = 'alr_1',
  Object? ticker = 'SAMPLE-CPI-27JAN',
  Object? type = 'result',
  Object? threshold,
  Object? createdAt = '2026-12-05T10:00:00Z',
}) => <String, Object?>{
  'id': id,
  'ticker': ticker,
  'type': type,
  'threshold': threshold,
  'createdAt': createdAt,
};

void main() {
  group('AlertType', () {
    test('reads every wire value and nothing else', () {
      for (final type in AlertType.values) {
        expect(AlertType.fromJson(type.wire), type);
      }
      for (final bad in <Object?>['Result', 'price', '', null, 1]) {
        expect(() => AlertType.fromJson(bad), throwsFormatException);
      }
    });

    test('custom alerts are the price ones; the standard three are free', () {
      expect(AlertType.values.where((type) => type.isCustom), <AlertType>[
        AlertType.priceAbove,
        AlertType.priceBelow,
      ]);
      expect(AlertType.standard, <AlertType>[
        AlertType.priceMove,
        AlertType.result,
        AlertType.closingSoon,
      ]);
    });
  });

  group('Alert', () {
    test('reads a standard alert', () {
      final alert = Alert.fromJson(_json());

      expect(alert.id, 'alr_1');
      expect(alert.ticker, 'SAMPLE-CPI-27JAN');
      expect(alert.type, AlertType.result);
      expect(alert.threshold, isNull);
      expect(alert.createdAt, DateTime.utc(2026, 12, 5, 10));
    });

    test('reads a custom alert with its Yes price', () {
      final alert = Alert.fromJson(
        _json(type: 'price_below', threshold: '0.4000'),
      );

      expect(alert.type, AlertType.priceBelow);
      expect(alert.threshold, Price.parse('0.40', 'threshold'));
    });

    test('a threshold comes with a custom alert only, between 0 and 1', () {
      for (final json in <Map<String, Object?>>[
        _json(type: 'price_above'),
        _json(threshold: '0.5000'),
        _json(type: 'price_above', threshold: '0.0000'),
        _json(type: 'price_above', threshold: '1.0000'),
        _json(type: 'price_above', threshold: 0.5),
      ]) {
        expect(() => Alert.fromJson(json), throwsFormatException);
      }
    });

    test('rejects a bad id, ticker, type or time', () {
      for (final json in <Map<String, Object?>>[
        _json(id: null),
        _json(id: ''),
        _json(id: '../me'),
        _json(id: 'alr 1'),
        _json(id: 'x' * 65),
        _json(ticker: 'sample-cpi'),
        _json(ticker: null),
        _json(type: 'everything'),
        _json(createdAt: null),
        _json(createdAt: 'yesterday'),
      ]) {
        expect(() => Alert.fromJson(json), throwsFormatException);
      }
      expect(() => Alert.fromJson(<Object?>[]), throwsFormatException);
    });

    test('reads a list, and only a list', () {
      final alerts = Alert.listFromJson(<String, Object?>{
        'items': <Object?>[_json(), _json(id: 'alr_2', type: 'price_move')],
      });

      expect(alerts.map((alert) => alert.id), <String>['alr_1', 'alr_2']);
      expect(() => alerts.add(alerts.first), throwsUnsupportedError);
      expect(
        () => Alert.listFromJson(<String, Object?>{'items': 'none'}),
        throwsFormatException,
      );
      expect(
        () => Alert.listFromJson(<String, Object?>{
          'items': <Object?>[_json(id: '')],
        }),
        throwsFormatException,
      );
    });

    test('isId accepts plain ids only', () {
      expect(Alert.isId('alr_sample-1'), isTrue);
      expect(Alert.isId('x' * 64), isTrue);
      for (final bad in <String>['', 'x' * 65, 'a/b', 'a.b', 'a b', 'é']) {
        expect(Alert.isId(bad), isFalse, reason: bad);
      }
    });
  });

  group('NewAlert', () {
    final sixty = Price.parse('0.60', 'threshold');

    test('a standard alert sends its ticker and type', () {
      const alert = NewAlert(
        ticker: 'SAMPLE-CPI-27JAN',
        type: AlertType.result,
      );

      expect(alert.isValid, isTrue);
      expect(alert.toJson(), <String, Object?>{
        'ticker': 'SAMPLE-CPI-27JAN',
        'type': 'result',
      });
    });

    test('a custom alert sends its threshold as a decimal string', () {
      final alert = NewAlert(
        ticker: 'SAMPLE-CPI-27JAN',
        type: AlertType.priceAbove,
        threshold: sixty,
      );

      expect(alert.isValid, isTrue);
      expect(alert.toJson(), <String, Object?>{
        'ticker': 'SAMPLE-CPI-27JAN',
        'type': 'price_above',
        'threshold': '0.6000',
      });
    });

    test('is invalid with a bad ticker or a threshold that does not fit', () {
      for (final alert in <NewAlert>[
        const NewAlert(ticker: 'bad ticker', type: AlertType.result),
        const NewAlert(ticker: 'SAMPLE-CPI-27JAN', type: AlertType.priceAbove),
        NewAlert(
          ticker: 'SAMPLE-CPI-27JAN',
          type: AlertType.closingSoon,
          threshold: sixty,
        ),
        const NewAlert(
          ticker: 'SAMPLE-CPI-27JAN',
          type: AlertType.priceBelow,
          threshold: Price.zero,
        ),
        const NewAlert(
          ticker: 'SAMPLE-CPI-27JAN',
          type: AlertType.priceBelow,
          threshold: Price.one,
        ),
      ]) {
        expect(alert.isValid, isFalse);
      }
    });
  });
}

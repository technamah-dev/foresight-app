import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/data/models/points.dart';

void main() {
  group('Points.parse', () {
    test('reads whole points and up to two decimal places', () {
      expect(Points.parse('10000.00', 'balance').hundredths, 1000000);
      expect(Points.parse('42', 'amount').hundredths, 4200);
      expect(Points.parse('0.5', 'amount').hundredths, 50);
      expect(Points.parse('0.05', 'amount').hundredths, 5);
      expect(Points.parse('-1.00', 'pnl').hundredths, -100);
      expect(Points.parse('-0.25', 'pnl').hundredths, -25);
      expect(
        Points.parse('999999999999999.99', 'big').hundredths,
        999999999999999 * 100 + 99,
      );
    });

    for (final raw in <String>[
      '',
      'abc',
      '1.234',
      '1.',
      '.5',
      '+1',
      ' 1',
      '1 ',
      '1e3',
      '1,000',
      '--1',
      '1000000000000000',
    ]) {
      test('rejects "$raw" and names only the field', () {
        expect(
          () => Points.parse(raw, 'balance'),
          throwsA(
            isA<FormatException>()
                .having((e) => e.message, 'message', contains('balance'))
                .having(
                  (e) => e.message,
                  'message',
                  raw.isEmpty ? anything : isNot(contains(raw)),
                ),
          ),
        );
      });
    }
  });

  group('Points.fromJson', () {
    test('null stays null', () {
      expect(Points.fromJson(null, 'fee'), isNull);
    });

    test('a string is parsed', () {
      expect(Points.fromJson('2.50', 'fee'), Points(250));
    });

    test('any other type is rejected', () {
      expect(
        () => Points.fromJson(2.5, 'fee'),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            'fee has the wrong type',
          ),
        ),
      );
    });
  });

  test('whole points and zero', () {
    expect(Points.whole(25).hundredths, 2500);
    expect(Points.zero.hundredths, 0);
    expect(Points(4299).wholePoints, 42);
    expect(Points(-150).wholePoints, -1);
  });

  test('adds, subtracts, negates and compares exactly', () {
    final a = Points(1050);
    final b = Points(25);

    expect(a + b, Points(1075));
    expect(a - b, Points(1025));
    expect(b - a, Points(-1025));
    expect(-a, Points(-1050));
    expect((b - a).isNegative, isTrue);
    expect(a.isNegative, isFalse);
    expect(Points.zero.isNegative, isFalse);
    expect(b < a, isTrue);
    expect(a <= a, isTrue);
    expect(a > b, isTrue);
    expect(b >= b, isTrue);
    expect(a < b, isFalse);
  });

  test('ten hundredths added ten times is exactly one point', () {
    var total = Points.zero;
    for (var i = 0; i < 10; i++) {
      total += Points(10);
    }
    expect(total, Points.whole(1));
  });

  group('Points.toJson', () {
    test('writes two decimal places and a minus sign for a loss', () {
      expect(Points.whole(25).toJson(), '25.00');
      expect(Points(5).toJson(), '0.05');
      expect(Points(-150).toJson(), '-1.50');
      expect(Points(-5).toJson(), '-0.05');
      expect(Points.zero.toJson(), '0.00');
    });

    test('round-trips through parse', () {
      for (final raw in <String>['0.00', '10000.00', '-42.10', '0.99']) {
        expect(Points.parse(raw, 'amount').toJson(), raw);
      }
    });
  });
}

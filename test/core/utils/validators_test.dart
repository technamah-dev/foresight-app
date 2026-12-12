import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/utils/validators.dart';

void main() {
  group('isEmail', () {
    test('accepts ordinary addresses, trimmed', () {
      for (final email in <String>[
        'a@example.com',
        'first.last+tag@sub.example.co.in',
        '  padded@example.com  ',
      ]) {
        expect(Validators.isEmail(email), isTrue, reason: email);
      }
    });

    test('rejects malformed and overlong addresses', () {
      for (final email in <String>[
        '',
        'plain',
        '@example.com',
        'a@',
        'a@example',
        'a@example.c',
        'a b@example.com',
        'a@@example.com',
        '${'a' * 250}@example.com',
      ]) {
        expect(Validators.isEmail(email), isFalse, reason: email);
      }
    });
  });

  group('isE164Phone', () {
    test('accepts a plus, a country code and up to 15 digits', () {
      expect(Validators.isE164Phone('+919876543210'), isTrue);
      expect(Validators.isE164Phone('+14155550123'), isTrue);
      expect(Validators.isE164Phone('+1234567'), isTrue);
      expect(Validators.isE164Phone('+123456789012345'), isTrue);
    });

    test('rejects everything else', () {
      for (final phone in <String>[
        '',
        '919876543210',
        '+0919876543210',
        '+123456',
        '+1234567890123456',
        '+91 98765 43210',
        '+91-9876543210',
      ]) {
        expect(Validators.isE164Phone(phone), isFalse, reason: phone);
      }
    });
  });

  test('isOtpCode wants exactly six digits', () {
    expect(Validators.isOtpCode('123456'), isTrue);
    expect(Validators.isOtpCode('12345'), isFalse);
    expect(Validators.isOtpCode('1234567'), isFalse);
    expect(Validators.isOtpCode('12345a'), isFalse);
    expect(Validators.isOtpCode(' 23456'), isFalse);
  });

  test('toE164 keeps only digits from both parts', () {
    expect(Validators.toE164('+91', '98765 43210'), '+919876543210');
    expect(Validators.toE164('91', '(415) 555-0123'), '+914155550123');
    expect(Validators.toE164('+1', ''), '+1');
  });

  group('ageOn', () {
    final birth = DateTime(2008, 6, 15);

    test('counts a year only once the birthday has passed', () {
      expect(Validators.ageOn(birth, DateTime(2026, 6, 14)), 17);
      expect(Validators.ageOn(birth, DateTime(2026, 6, 15)), 18);
      expect(Validators.ageOn(birth, DateTime(2026, 5, 30)), 17);
      expect(Validators.ageOn(birth, DateTime(2026, 7)), 18);
    });

    test('ignores the time of day', () {
      expect(Validators.ageOn(birth, DateTime(2026, 6, 15, 0, 0, 1)), 18);
      expect(
        Validators.ageOn(DateTime(2008, 6, 15, 23), DateTime(2026, 6, 15)),
        18,
      );
    });

    test('29 February birthdays turn over on 1 March in common years', () {
      final leap = DateTime(2008, 2, 29);

      expect(Validators.ageOn(leap, DateTime(2026, 2, 28)), 17);
      expect(Validators.ageOn(leap, DateTime(2026, 3)), 18);
      expect(Validators.ageOn(leap, DateTime(2028, 2, 29)), 20);
    });

    test('a future date of birth is a negative age', () {
      expect(Validators.ageOn(DateTime(2030), DateTime(2026, 12, 12)), -4);
    });
  });

  group('isMarketTicker', () {
    test('accepts the server spellings', () {
      for (final ticker in <String>[
        'SAMPLE-CPI-27JAN',
        'KXCPI-27JAN-T0.3',
        'A',
        'INX_2026.Q1-B4700',
        'X' * 100,
      ]) {
        expect(Validators.isMarketTicker(ticker), isTrue, reason: ticker);
      }
    });

    test('rejects anything that could change a request path', () {
      for (final ticker in <String>[
        '',
        'sample-cpi',
        '-CPI',
        '.CPI',
        'CPI/../me',
        'CPI?x=1',
        'CPI 27',
        'CPI%2F',
        'X' * 101,
      ]) {
        expect(Validators.isMarketTicker(ticker), isFalse, reason: ticker);
      }
    });
  });
}

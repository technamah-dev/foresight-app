import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/security/redactor.dart';

const _redactor = Redactor();
const String _mask = Redactor.mask;

String _redact(String input) => _redactor.redact(input);

void main() {
  group('free text', () {
    test('bearer tokens, in any case', () {
      expect(
        _redact('header Bearer abc.def-123 sent'),
        'header Bearer $_mask sent',
      );
      expect(_redact('bearer xyz'), 'bearer $_mask');
    });

    test('JWT-like tokens', () {
      expect(
        _redact('got eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxIn0.c2ln-bmF0_dXJl ok'),
        'got $_mask ok',
      );
    });

    test('key=value and query strings keep the key', () {
      expect(_redact('otp=123456'), 'otp=$_mask');
      expect(
        _redact('/me?email=sample%40example.com&category=economy&page=2'),
        '/me?email=$_mask&category=economy&page=2',
      );
      expect(_redact('refresh_token = abc'), 'refresh_token = $_mask');
    });

    test('key: value keeps the key and masks the whole value', () {
      expect(_redact('password: hunter2'), 'password: $_mask');
      expect(
        _redact('name: Sample Trader, region: IN'),
        'name: $_mask, region: IN',
      );
    });

    test('camelCase, snake_case and kebab-case keys', () {
      for (final key in <String>[
        'refreshToken',
        'refresh_token',
        'Refresh-Token',
        'X-Firebase-AppCheck',
        'Idempotency-Key',
        'dateOfBirth',
        'first_name',
        // Any key ending in token, secret or password.
        'sessionToken',
        'client_secret',
        'newPassword',
      ]) {
        expect(_redact('$key: abc'), '$key: $_mask', reason: key);
        expect(_redact('$key=abc'), '$key=$_mask', reason: key);
      }
    });

    test('quoted JSON pairs keep the key; others stay readable', () {
      expect(
        _redact('{"accessToken": "abc", "ticker": "SAMPLE-CPI-27JAN"}'),
        '{"accessToken": "$_mask", "ticker": "SAMPLE-CPI-27JAN"}',
      );
      expect(
        _redact('{"lat": 19.07, "lng": 72.87, "price": "0.42"}'),
        '{"lat": "$_mask", "lng": "$_mask", "price": "0.42"}',
      );
      expect(_redact("{'otp': '123456'}"), '{\'otp\': "$_mask"}');
      expect(
        _redact(r'{"code": "a \"quoted\" value", "status": "open"}'),
        '{"code": "$_mask", "status": "open"}',
      );
    });

    test('nested JSON: whole flat values and every inner pair', () {
      expect(
        _redact('{"location": {"lat": 19.07, "lng": 72.87}}'),
        '{"location": "$_mask"}',
      );
      expect(
        _redact('{"user": {"email": "a@b.co", "ticker": "SAMPLE-CPI-27JAN"}}'),
        '{"user": {"email": "$_mask", "ticker": "SAMPLE-CPI-27JAN"}}',
      );
      expect(
        _redact('{"a": {"b": {"otp": 123456, "side": "yes"}}}'),
        '{"a": {"b": {"otp": "$_mask", "side": "yes"}}}',
      );
      expect(
        _redact('{"items": [{"phone": "x"}, {"id": 7}]}'),
        '{"items": [{"phone": "$_mask"}, {"id": "$_mask"}]}',
      );
    });

    test('emails', () {
      expect(
        _redact('sent to sample.trader+test@example.co.uk today'),
        'sent to $_mask today',
      );
    });

    test('UUIDs (request ids, idempotency keys, device ids)', () {
      expect(
        _redact('request 123e4567-E89B-12d3-a456-426614174000 failed'),
        'request $_mask failed',
      );
    });

    test('our id prefixes', () {
      expect(
        _redact('usr_sample_1 placed ord_9f2 and act_x'),
        '$_mask placed $_mask and $_mask',
      );
    });

    test('Indian and US phone numbers', () {
      for (final phone in <String>[
        '+91 98765 43210',
        '+919876543210',
        '98765-43210',
        '9876543210',
        '(415) 555-2671',
        '+1 415-555-2671',
        '415 555 2671',
      ]) {
        expect(_redact('call $phone now'), 'call $_mask now', reason: phone);
      }
    });

    test('the rules apply in order', () {
      // A bearer JWT is caught by the first rule, an email in a sensitive
      // pair by the third.
      expect(_redact('Bearer eyJa.eyJb.c'), 'Bearer $_mask');
      expect(_redact('email: a@b.co'), 'email: $_mask');
    });

    test('market data, paths, codes and times stay readable', () {
      for (final text in <String>[
        'GET /markets/SAMPLE-CPI-27JAN 200 0.42',
        '→ GET /markets?category=economy&cursor=page_2',
        '← 503 POST /practice/orders 123ms',
        'SAMPLE-BTC-27JAN-100K at 0.27, volume 40310',
        'closes 2026-12-11T09:00:00Z, opened 2026-12-01T14:00:00.000Z',
        'on 2026-12-11 at 09:30:00',
        'balance 10000.00, price 0.99, status code of 404',
      ]) {
        expect(_redact(text), text, reason: text);
      }
    });

    test('empty text stays empty', () {
      expect(_redact(''), '');
    });
  });

  group('redactJson', () {
    test('masks sensitive keys at any depth, in maps and lists', () {
      final input = <String, Object?>{
        'user': <String, Object?>{
          'email': 'sample@example.com',
          'id': 7,
          'tickers': <Object?>['SAMPLE-CPI-27JAN'],
        },
        'items': <Object?>[
          <String, Object?>{'phone': '+91 98765 43210'},
          <String, Object?>{'note': 'call 9876543210', 'side': 'yes'},
        ],
        'accessToken': null,
        'X-Firebase-AppCheck': 'app-check',
      };

      expect(_redactor.redactJson(input), <String, Object?>{
        'user': <String, Object?>{
          'email': _mask,
          'id': _mask,
          'tickers': <Object?>['SAMPLE-CPI-27JAN'],
        },
        'items': <Object?>[
          <String, Object?>{'phone': _mask},
          <String, Object?>{'note': 'call $_mask', 'side': 'yes'},
        ],
        'accessToken': _mask,
        'X-Firebase-AppCheck': _mask,
      });
    });

    test('numbers stay unless they look like a phone number', () {
      expect(
        _redactor.redactJson(<String, Object?>{
          'price': 0.42,
          'volume': 18250,
          'count': 9876543210,
          'open': true,
          'cursor': null,
        }),
        <String, Object?>{
          'price': 0.42,
          'volume': 18250,
          'count': _mask,
          'open': true,
          'cursor': null,
        },
      );
    });

    test('redacts keys too and stringifies non-string keys', () {
      expect(
        _redactor.redactJson(<Object?, Object?>{
          'sample@example.com': 1,
          2: 'two',
        }),
        <String, Object?>{_mask: 1, '2': 'two'},
      );
    });

    test('returns a copy and leaves the input alone', () {
      final inner = <String, Object?>{'otp': '123456'};
      final input = <String, Object?>{'wrapper': inner};

      final output = _redactor.redactJson(input)! as Map<String, Object?>;

      expect(inner['otp'], '123456');
      expect(identical(output['wrapper'], inner), isFalse);
    });

    test('scalars at the top level', () {
      expect(_redactor.redactJson('mail a@b.co'), 'mail $_mask');
      expect(_redactor.redactJson(42), 42);
      expect(_redactor.redactJson(null), isNull);
    });
  });

  test('isSensitiveKey normalises case, underscores and dashes', () {
    expect(Redactor.isSensitiveKey('ACCESS_TOKEN'), isTrue);
    expect(Redactor.isSensitiveKey('user-id'), isTrue);
    expect(Redactor.isSensitiveKey('ticker'), isFalse);
    expect(Redactor.isSensitiveKey('category'), isFalse);
  });
}

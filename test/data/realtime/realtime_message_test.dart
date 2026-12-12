import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/data/models/price.dart';
import 'package:foresight/data/realtime/realtime_message.dart';

void main() {
  group('parse', () {
    test('a ticker message', () {
      final message = RealtimeMessage.parse(
        jsonEncode(<String, Object?>{
          'type': 'ticker',
          'ticker': 'KX-1',
          'yesBid': '0.4100',
          'yesAsk': '0.4300',
          'lastPrice': '0.4200',
          'volume': '10.00',
          'openInterest': '5.00',
          'ts': 1765450800,
        }),
      );

      final tick = (message! as TickerMessage).tick;
      expect(tick.ticker, 'KX-1');
      expect(tick.lastPrice, Price(4200));
      expect(tick.time, DateTime.utc(2025, 12, 11, 11));
    });

    test('subscribed, unsubscribed and errors', () {
      final subscribed = RealtimeMessage.parse(
        '{"type":"subscribed","tickers":["A","B-1"]}',
      );
      final unsubscribed = RealtimeMessage.parse(
        '{"type":"unsubscribed","tickers":[]}',
      );

      expect((subscribed! as SubscribedMessage).tickers, <String>['A', 'B-1']);
      expect((unsubscribed! as UnsubscribedMessage).tickers, isEmpty);
      for (final code in <String>['bad_request', 'too_many_subscriptions']) {
        expect(
          (RealtimeMessage.parse('{"type":"error","code":"$code"}')!
                  as ErrorMessage)
              .code,
          code,
        );
      }
    });

    test('an unknown error code never carries server text', () {
      for (final frame in <String>[
        '{"type":"error","code":"secret 123456"}',
        '{"type":"error","code":7}',
        '{"type":"error"}',
      ]) {
        expect(
          (RealtimeMessage.parse(frame)! as ErrorMessage).code,
          'unknown',
          reason: frame,
        );
      }
    });

    test('drops binary, oversized, malformed and unknown frames', () {
      final big = jsonEncode(<String, Object?>{
        'type': 'subscribed',
        'tickers': <String>['A'],
        'pad': 'x' * 4096,
      });
      final multibyte = jsonEncode(<String, Object?>{
        'type': 'subscribed',
        'tickers': <String>['A'],
        'pad': 'é' * 2040,
      });
      expect(multibyte.length, lessThan(4096));
      expect(utf8.encode(multibyte).length, greaterThan(4096));

      for (final frame in <Object?>[
        null,
        <int>[123, 125],
        big,
        multibyte,
        '',
        'not json',
        '[]',
        '"ticker"',
        '{}',
        '{"type":"pong"}',
        '{"type":"ticker"}',
        '{"type":"ticker","ticker":"bad ticker"}',
        '{"type":"ticker","ticker":"KX-1","yesBid":0.41}',
        '{"type":"ticker","ticker":"KX-1","ts":-5}',
        '{"type":"subscribed","tickers":"A"}',
        '{"type":"subscribed","tickers":["a/b"]}',
        '{"type":"subscribed","tickers":[1]}',
      ]) {
        expect(RealtimeMessage.parse(frame), isNull, reason: '$frame');
      }
    });

    test('a frame of exactly 4 KiB is read', () {
      final head = jsonEncode(<String, Object?>{
        'type': 'subscribed',
        'tickers': <String>['A'],
        'pad': '',
      });
      final frame = head.replaceFirst(
        '"pad":""',
        '"pad":"${'x' * (4096 - head.length)}"',
      );

      expect(utf8.encode(frame).length, 4096);
      expect(RealtimeMessage.parse(frame), isA<SubscribedMessage>());
    });
  });

  group('outgoing', () {
    test('subscribe and unsubscribe in the BFF shape', () {
      expect(RealtimeMessage.subscribe(<String>['A', 'B']), <String>[
        '{"op":"subscribe","tickers":["A","B"]}',
      ]);
      expect(RealtimeMessage.unsubscribe(<String>['A']), <String>[
        '{"op":"unsubscribe","tickers":["A"]}',
      ]);
      expect(RealtimeMessage.subscribe(const <String>[]), isEmpty);
    });

    test('at most 20 tickers a frame, and every frame fits in 4 KiB', () {
      final tickers = <String>[
        for (var i = 0; i < 45; i++) '${'X' * 97}$i'.padRight(100, 'Z'),
      ];

      final frames = RealtimeMessage.subscribe(tickers);

      expect(frames, hasLength(3));
      final sent = <String>[];
      for (final frame in frames) {
        expect(utf8.encode(frame).length, lessThanOrEqualTo(4096));
        final json = jsonDecode(frame) as Map<String, Object?>;
        final batch = (json['tickers']! as List<Object?>).cast<String>();
        expect(batch.length, lessThanOrEqualTo(20));
        sent.addAll(batch);
      }
      expect(sent, tickers);
    });
  });
}

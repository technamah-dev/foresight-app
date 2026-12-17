import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/errors/app_exception.dart';
import 'package:foresight/core/network/api_endpoints.dart';
import 'package:foresight/data/datasources/remote/practice_remote_data_source.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/points.dart';
import 'package:foresight/data/models/practice.dart';

import '../../../helpers/recording_api_client.dart';

const _key = '3f2b8c1e-9d4a-4b7e-8a1c-2e5f6a7b8c9d';
const _ticker = 'SAMPLE-CPI-27JAN';

Map<String, Object?> _fill({String ticker = _ticker, String side = 'yes'}) =>
    <String, Object?>{
      'orderId': 'ord_1',
      'status': 'filled',
      'ticker': ticker,
      'side': side,
      'contracts': 58,
      'averagePrice': '0.43',
      'cost': '24.94',
      'fee': '0.00',
      'maxPayout': '58.00',
      'maxLoss': '24.94',
      'filledAt': '2026-12-12T09:00:00Z',
    };

Map<String, Object?> _position([String ticker = _ticker]) => <String, Object?>{
  'ticker': ticker,
  'side': 'yes',
  'contracts': 100,
  'averagePrice': '0.42',
  'currentPrice': '0.43',
  'cost': '42.00',
  'marketValue': '43.00',
  'unrealizedPnl': '1.00',
  'maxPayout': '100.00',
  'status': 'open',
  'openedAt': '2026-12-09T15:20:00Z',
};

Map<String, Object?> _closed([String ticker = _ticker]) => <String, Object?>{
  'ticker': ticker,
  'side': 'yes',
  'contracts': 100,
  'exitPrice': '0.43',
  'proceeds': '43.00',
  'realizedPnl': '1.00',
  'fee': '0.00',
  'closedAt': '2026-12-11T10:05:00Z',
};

OrderRequest _order({
  String ticker = _ticker,
  MarketSide side = MarketSide.yes,
  int amount = 25,
}) => OrderRequest(ticker: ticker, side: side, amount: Points.whole(amount));

void main() {
  late RecordingApiClient api;
  late PracticeRemoteDataSource source;

  setUp(() {
    api = RecordingApiClient();
    source = PracticeRemoteDataSource(api);
  });

  group('placeOrder', () {
    test('posts the order with its idempotency key', () async {
      api.respond = (_) => _fill();

      final fill = await source.placeOrder(_order(), idempotencyKey: _key);

      final call = api.calls.single;
      expect(call.method, 'POST');
      expect(call.path, ApiEndpoints.practiceOrders);
      expect(call.idempotencyKey, _key);
      expect(call.authenticated, isTrue);
      expect(call.body, <String, Object?>{
        'ticker': _ticker,
        'side': 'yes',
        'amount': '25.00',
      });
      expect(fill.contracts, 58);
    });

    test('a fill for another market or side is malformed', () async {
      api.respond = (_) => _fill(ticker: 'SAMPLE-OTHER');
      await expectLater(
        source.placeOrder(_order(), idempotencyKey: _key),
        throwsFormatException,
      );

      api.respond = (_) => _fill(side: 'no');
      await expectLater(
        source.placeOrder(_order(), idempotencyKey: _key),
        throwsFormatException,
      );
    });

    test('nothing is sent for a bad ticker, amount or key', () async {
      await expectLater(
        source.placeOrder(_order(ticker: '../me'), idempotencyKey: _key),
        throwsA(isA<NotFoundException>()),
      );
      for (final amount in <int>[0, -5]) {
        await expectLater(
          source.placeOrder(_order(amount: amount), idempotencyKey: _key),
          throwsA(
            isA<ValidationException>().having(
              (e) => e.fields,
              'fields',
              <String>{'amount'},
            ),
          ),
        );
      }
      await expectLater(
        source.placeOrder(_order(), idempotencyKey: 'again'),
        throwsA(
          isA<ArgumentError>().having(
            (e) => e.toString(),
            'message',
            isNot(contains('again')),
          ),
        ),
      );
      expect(api.calls, isEmpty);
    });

    test('server rejections pass through unchanged', () async {
      api.respond = (_) =>
          throw const TradeRejectedException(TradeRejection.marketClosed);

      await expectLater(
        source.placeOrder(_order(), idempotencyKey: _key),
        throwsA(isA<TradeRejectedException>()),
      );
    });
  });

  test('reads the portfolio', () async {
    api.respond = (_) => <String, Object?>{
      'balance': '10000.00',
      'unit': 'practice_points',
      'openPositionsValue': '0.00',
      'forecastScore': <String, Object?>{'brier': null, 'resolvedCount': 0},
      'positions': <Object?>[],
    };

    final portfolio = await source.portfolio();

    expect(api.calls.single.method, 'GET');
    expect(api.calls.single.path, ApiEndpoints.practicePortfolio);
    expect(portfolio.balance, Points.whole(10000));
  });

  group('position', () {
    test('reads one position', () async {
      api.respond = (_) => _position();

      final position = await source.position(_ticker);

      expect(api.calls.single.path, ApiEndpoints.practicePosition(_ticker));
      expect(position.contracts, 100);
    });

    test('another market is malformed; a bad ticker is never sent', () async {
      api.respond = (_) => _position('SAMPLE-OTHER');
      await expectLater(source.position(_ticker), throwsFormatException);
      api.calls.clear();

      await expectLater(
        source.position('kx-1'),
        throwsA(isA<NotFoundException>()),
      );
      expect(api.calls, isEmpty);
    });
  });

  group('closePosition', () {
    test('posts the close with its idempotency key', () async {
      api.respond = (_) => _closed();

      final closed = await source.closePosition(_ticker, idempotencyKey: _key);

      final call = api.calls.single;
      expect(call.method, 'POST');
      expect(call.path, ApiEndpoints.closePracticePosition(_ticker));
      expect(call.idempotencyKey, _key);
      expect(call.body, isNull);
      expect(closed.realizedPnl, Points.whole(1));
    });

    test('another market is malformed', () async {
      api.respond = (_) => _closed('SAMPLE-OTHER');

      await expectLater(
        source.closePosition(_ticker, idempotencyKey: _key),
        throwsFormatException,
      );
    });

    test('nothing is sent for a bad ticker or key', () async {
      await expectLater(
        source.closePosition('KX/1', idempotencyKey: _key),
        throwsA(isA<NotFoundException>()),
      );
      await expectLater(
        source.closePosition(_ticker, idempotencyKey: ''),
        throwsArgumentError,
      );
      expect(api.calls, isEmpty);
    });
  });

  test('reads activity pages with the cursor', () async {
    api.respond = (call) => <String, Object?>{
      'items': <Object?>[],
      'cursor': call.query['cursor'] == null ? 'next' : null,
    };

    final first = await source.activity();
    final second = await source.activity(cursor: 'next');

    expect(api.calls.first.path, ApiEndpoints.practiceActivity);
    expect(api.calls.first.query, <String, Object?>{'cursor': null});
    expect(api.calls.last.query, <String, Object?>{'cursor': 'next'});
    expect(first.cursor, 'next');
    expect(second.hasMore, isFalse);
  });
}

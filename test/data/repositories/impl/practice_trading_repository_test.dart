import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/errors/app_exception.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/datasources/remote/practice_remote_data_source.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/points.dart';
import 'package:foresight/data/models/practice.dart';
import 'package:foresight/data/repositories/impl/kalshi_tsv_trading_repository.dart';
import 'package:foresight/data/repositories/impl/practice_trading_repository.dart';

import '../../../helpers/recording_api_client.dart';
import '../../../helpers/recording_logger.dart';

const _key = '3f2b8c1e-9d4a-4b7e-8a1c-2e5f6a7b8c9d';
const _ticker = 'SAMPLE-CPI-27JAN';

final _order = OrderRequest(
  ticker: _ticker,
  side: MarketSide.yes,
  amount: Points.whole(25),
);

T _ok<T>(Result<T> result) => switch (result) {
  Ok(:final value) => value,
  Err(:final failure) => fail('expected Ok, got $failure'),
};

AppFailure _err<T>(Result<T> result) => switch (result) {
  Ok() => fail('expected Err'),
  Err(:final failure) => failure,
};

void main() {
  late RecordingApiClient api;
  late RecordingLogger logger;
  late PracticeTradingRepository repository;

  setUp(() {
    api = RecordingApiClient();
    logger = RecordingLogger();
    repository = PracticeTradingRepository(
      remote: PracticeRemoteDataSource(api),
      logger: logger,
    );
  });

  test('a fill comes back Ok, and the same key is sent on a retry', () async {
    var attempts = 0;
    api.respond = (_) {
      if (attempts++ == 0) throw const NetworkException();
      return <String, Object?>{
        'orderId': 'ord_1',
        'status': 'filled',
        'ticker': _ticker,
        'side': 'yes',
        'contracts': 58,
        'averagePrice': '0.43',
        'cost': '24.94',
        'fee': '0.00',
        'maxPayout': '58.00',
        'maxLoss': '24.94',
        'filledAt': '2026-12-12T09:00:00Z',
      };
    };

    expect(
      _err(await repository.placeOrder(_order, idempotencyKey: _key)),
      isA<NetworkFailure>(),
    );
    final fill = _ok(await repository.placeOrder(_order, idempotencyKey: _key));

    expect(fill.orderId, 'ord_1');
    expect(api.calls.map((call) => call.idempotencyKey), <String>[_key, _key]);
  });

  test('each trade rejection maps to its failure', () async {
    for (final rejection in TradeRejection.values) {
      api.respond = (_) => throw TradeRejectedException(rejection);

      final failure = _err(
        await repository.placeOrder(_order, idempotencyKey: _key),
      );

      expect(
        failure,
        isA<TradeRejectedFailure>().having(
          (f) => f.reason,
          'reason',
          rejection,
        ),
      );
    }
  });

  test('a 400 invalid order is a validation failure', () async {
    api.respond = (_) => throw const ValidationException();

    expect(
      _err(await repository.placeOrder(_order, idempotencyKey: _key)),
      isA<ValidationFailure>(),
    );
  });

  test('a malformed answer is an unknown failure, logged by type', () async {
    api.respond = (_) => <String, Object?>{'status': 'pending'};

    expect(
      _err(await repository.placeOrder(_order, idempotencyKey: _key)),
      isA<UnknownFailure>(),
    );
    expect(logger.lines.single, contains('FormatException'));
    expect(logger.lines.single, isNot(contains(_key)));
  });

  test('a bad key is a bug: an unknown failure, nothing sent', () async {
    expect(
      _err(await repository.placeOrder(_order, idempotencyKey: 'x')),
      isA<UnknownFailure>(),
    );
    expect(api.calls, isEmpty);
  });

  test('portfolio and activity come back Ok', () async {
    api.respond = (call) => call.path.endsWith('portfolio')
        ? <String, Object?>{
            'balance': '10000.00',
            'unit': 'practice_points',
            'openPositionsValue': '0.00',
            'forecastScore': <String, Object?>{
              'brier': null,
              'resolvedCount': 0,
            },
            'positions': <Object?>[],
          }
        : <String, Object?>{'items': <Object?>[], 'cursor': null};

    expect(_ok(await repository.portfolio()).balance, Points.whole(10000));
    expect(_ok(await repository.activity(cursor: 'c1')).hasMore, isFalse);
    expect(api.calls.last.query, <String, Object?>{'cursor': 'c1'});
  });

  test('no position is Ok(null); other failures stay failures', () async {
    api.respond = (_) => throw const NotFoundException();
    expect(_ok(await repository.position(_ticker)), isNull);
    // A ticker that can never be a market holds no position either.
    expect(_ok(await repository.position('../me')), isNull);

    api.respond = (_) => throw const ServerException(statusCode: 503);
    expect(_err(await repository.position(_ticker)), isA<ServerFailure>());
  });

  test('a position comes back Ok', () async {
    api.respond = (_) => <String, Object?>{
      'ticker': _ticker,
      'side': 'no',
      'contracts': 10,
      'averagePrice': '0.50',
      'cost': '5.00',
      'maxPayout': '10.00',
      'status': 'settled',
      'realizedPnl': '5.00',
      'result': 'no',
      'payout': '10.00',
      'openedAt': '2026-12-01T09:00:00Z',
    };

    final position = _ok(await repository.position(_ticker));

    expect(position?.isSettled, isTrue);
    expect(position?.won, isTrue);
  });

  test('closing sends the key and returns the realized P/L', () async {
    api.respond = (_) => <String, Object?>{
      'ticker': _ticker,
      'side': 'yes',
      'contracts': 100,
      'exitPrice': '0.43',
      'proceeds': '43.00',
      'realizedPnl': '1.00',
      'fee': '0.00',
      'closedAt': '2026-12-11T10:05:00Z',
    };

    final closed = _ok(
      await repository.closePosition(_ticker, idempotencyKey: _key),
    );

    expect(closed.realizedPnl, Points.whole(1));
    expect(api.calls.single.idempotencyKey, _key);

    api.respond = (_) => throw const NotFoundException();
    expect(
      _err(await repository.closePosition(_ticker, idempotencyKey: _key)),
      isA<NotFoundFailure>(),
    );
  });

  group('KalshiTsvTradingRepository (Phase 2 stub)', () {
    test('every call fails without sending anything', () async {
      const stub = KalshiTsvTradingRepository();

      expect(
        _err(await stub.placeOrder(_order, idempotencyKey: _key)),
        isA<UnknownFailure>(),
      );
      expect(_err(await stub.portfolio()), isA<UnknownFailure>());
      expect(_err(await stub.position(_ticker)), isA<UnknownFailure>());
      expect(
        _err(await stub.closePosition(_ticker, idempotencyKey: _key)),
        isA<UnknownFailure>(),
      );
      expect(_err(await stub.activity()), isA<UnknownFailure>());
    });
  });
}

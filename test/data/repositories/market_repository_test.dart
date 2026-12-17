import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/errors/app_exception.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/network/api_endpoints.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:foresight/core/utils/logger.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/datasources/remote/markets_remote_data_source.dart';
import 'package:foresight/data/models/candle.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/market_query.dart';
import 'package:foresight/data/repositories/impl/market_repository_impl.dart';

import '../../helpers/fake_session_manager.dart';
import '../../helpers/recording_api_client.dart';
import '../../helpers/recording_logger.dart';

Map<String, Object?> _market(String ticker) => <String, Object?>{
  'ticker': ticker,
  'eventTicker': 'KX',
  'seriesTicker': 'KXS',
  'title': 'Title',
  'category': 'crypto',
  'status': 'open',
};

/// Answers like the BFF: a page per cursor, a market per ticker, candles per
/// range.
Object? _answer(ApiCall call) {
  if (call.path == ApiEndpoints.markets) {
    final cursor = call.query['cursor'];
    return <String, Object?>{
      'markets': <Object?>[_market(cursor == null ? 'KX-1' : 'KX-2')],
      'nextCursor': cursor == null ? 'page_2' : null,
    };
  }
  if (call.path.endsWith('/candles')) {
    return <String, Object?>{
      'ticker': 'KX-1',
      'range': call.query['range'],
      'periodMinutes': 60,
      'candles': <Object?>[],
    };
  }
  return _market('KX-1');
}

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
  late FakeSessionManager session;
  late DateTime now;
  late RecordingLogger logger;
  late MarketRepositoryImpl repository;

  int calls(String path) => api.calls.where((c) => c.path == path).length;

  setUp(() {
    api = RecordingApiClient(_answer);
    session = FakeSessionManager();
    now = DateTime.utc(2026, 12, 12, 9);
    logger = RecordingLogger();
    repository = MarketRepositoryImpl(
      remote: MarketsRemoteDataSource(api),
      sessionEvents: session.events,
      now: () => now,
      logger: logger,
    );
  });

  tearDown(() => repository.dispose());

  group('list', () {
    test('keeps each page of each query for 30 seconds', () async {
      final query = MarketQuery();

      final first = _ok(await repository.list(query));
      _ok(await repository.list(query, cursor: first.nextCursor));
      _ok(await repository.list(query));
      _ok(await repository.list(query, cursor: 'page_2'));
      expect(api.calls, hasLength(2));

      _ok(await repository.list(MarketQuery(search: 'btc')));
      expect(api.calls, hasLength(3), reason: 'another query');

      now = now.add(MarketRepositoryImpl.listTtl);
      _ok(await repository.list(query));
      expect(api.calls, hasLength(4));
    });

    test('refreshing the first page forgets every page of the query', () async {
      final query = MarketQuery();
      final other = MarketQuery(category: MarketCategory.crypto);
      await repository.list(query);
      await repository.list(query, cursor: 'page_2');
      await repository.list(other);

      _ok(await repository.list(query, refresh: true));
      await repository.list(query, cursor: 'page_2');
      await repository.list(other);

      expect(api.calls, hasLength(5));
      expect(api.calls.where((c) => c.query.isEmpty), isEmpty);
    });

    test('refreshing a later page reloads that page only', () async {
      final query = MarketQuery();
      await repository.list(query);
      await repository.list(query, cursor: 'page_2');

      await repository.list(query, cursor: 'page_2', refresh: true);
      await repository.list(query);

      expect(api.calls, hasLength(3));
    });
  });

  test('keeps a market for 15 seconds; refresh reloads it', () async {
    final path = ApiEndpoints.market('KX-1');

    expect(_ok(await repository.detail('KX-1')).market.ticker, 'KX-1');
    now = now.add(const Duration(seconds: 14));
    await repository.detail('KX-1');
    expect(calls(path), 1);

    await repository.detail('KX-1', refresh: true);
    expect(calls(path), 2);

    now = now.add(MarketRepositoryImpl.detailTtl);
    await repository.detail('KX-1');
    expect(calls(path), 3);
  });

  test('keeps the candles of each range for 60 seconds', () async {
    final path = ApiEndpoints.candles('KX-1');

    final day = _ok(await repository.candles('KX-1', CandleRange.day));
    await repository.candles('KX-1', CandleRange.day);
    final week = _ok(await repository.candles('KX-1', CandleRange.week));
    expect(day.range, CandleRange.day);
    expect(week.range, CandleRange.week);
    expect(calls(path), 2);

    await repository.candles('KX-1', CandleRange.day, refresh: true);
    expect(calls(path), 3);

    now = now.add(MarketRepositoryImpl.candlesTtl);
    await repository.candles('KX-1', CandleRange.week);
    expect(calls(path), 4);
  });

  test('every session change forgets everything', () async {
    for (final event in SessionEvent.values) {
      await repository.list(MarketQuery());
      await repository.detail('KX-1');
      await repository.candles('KX-1', CandleRange.all);
      final before = api.calls.length;

      session.emit(event);
      await pumpEventQueue();
      await repository.list(MarketQuery());
      await repository.detail('KX-1');
      await repository.candles('KX-1', CandleRange.all);

      expect(api.calls.length, before + 3, reason: event.name);
    }
  });

  test('failures are mapped and not kept', () async {
    api.respond = (_) => throw const NotFoundException();
    expect(_err(await repository.detail('KX-1')), isA<NotFoundFailure>());
    expect(_err(await repository.detail('bad ticker')), isA<NotFoundFailure>());

    api.respond = (_) => throw const NetworkException();
    expect(_err(await repository.list(MarketQuery())), isA<NetworkFailure>());
    expect(
      _err(await repository.candles('KX-1', CandleRange.day)),
      isA<NetworkFailure>(),
    );

    api.respond = _answer;
    _ok(await repository.detail('KX-1'));
    _ok(await repository.list(MarketQuery()));
    expect(logger.records, isEmpty, reason: 'expected failures are quiet');
  });

  test('a malformed answer is an unknown failure, logged by type', () async {
    api.respond = (_) => <String, Object?>{'ticker': 'KX-1'};

    expect(_err(await repository.detail('KX-1')), isA<UnknownFailure>());

    expect(logger.messagesAt(LogLevel.warning), <String>[
      'unexpected error: FormatException',
    ]);
  });

  test('a session change during a load keeps nothing stale', () async {
    final answer = Completer<Object?>();
    api.respond = (_) => answer.future;

    final pending = repository.detail('KX-1');
    await pumpEventQueue();
    session.emit(SessionEvent.signedOut);
    await pumpEventQueue();
    answer.complete(_market('KX-1'));
    _ok(await pending);

    api.respond = _answer;
    await repository.detail('KX-1');
    expect(calls(ApiEndpoints.market('KX-1')), 2);
  });

  test('the orderbook is never cached', () async {
    api.respond = (_) => <String, Object?>{
      'ticker': 'KX-1',
      'yesBids': <Object?>[],
      'noBids': <Object?>[],
    };

    _ok(await repository.orderbook('KX-1'));
    _ok(await repository.orderbook('KX-1'));

    expect(calls(ApiEndpoints.orderbook('KX-1')), 2);

    api.respond = (_) => throw const NetworkException();
    expect(_err(await repository.orderbook('KX-1')), isA<NetworkFailure>());
  });
}

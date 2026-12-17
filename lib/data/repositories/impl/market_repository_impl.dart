import 'dart:async';

import 'package:foresight/core/errors/error_mapper.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:foresight/core/utils/logger.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/ttl_cache.dart';
import 'package:foresight/data/datasources/remote/markets_remote_data_source.dart';
import 'package:foresight/data/models/candle.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/market_page.dart';
import 'package:foresight/data/models/market_query.dart';
import 'package:foresight/data/models/orderbook.dart';
import 'package:foresight/data/repositories/market_repository.dart';

final class MarketRepositoryImpl implements MarketRepository {
  MarketRepositoryImpl({
    required this._remote,
    required Stream<SessionEvent> sessionEvents,
    DateTime Function()? now,
    this._logger = const SilentLogger(),
  }) : _pages = KeyedTtlCache<(MarketQuery, String?), MarketPage>(
         ttl: listTtl,
         now: now,
       ),
       _details = KeyedTtlCache<String, MarketDetail>(ttl: detailTtl, now: now),
       _candles = KeyedTtlCache<(String, CandleRange), CandleSeries>(
         ttl: candlesTtl,
         now: now,
       ) {
    _subscription = sessionEvents.listen((_) => _clear());
  }

  static const listTtl = Duration(seconds: 30);
  static const detailTtl = Duration(seconds: 15);
  static const candlesTtl = Duration(seconds: 60);

  final MarketsRemoteDataSource _remote;
  final AppLogger _logger;
  final KeyedTtlCache<(MarketQuery, String?), MarketPage> _pages;
  final KeyedTtlCache<String, MarketDetail> _details;
  final KeyedTtlCache<(String, CandleRange), CandleSeries> _candles;
  late final StreamSubscription<SessionEvent> _subscription;

  @override
  Future<Result<MarketPage>> list(
    MarketQuery query, {
    String? cursor,
    bool refresh = false,
  }) => ErrorMapper.guard(() {
    if (refresh) {
      // A new first page may lead to different later pages.
      cursor == null
          ? _pages.removeWhere((key) => key.$1 == query)
          : _pages.remove((query, cursor));
    }
    return _pages.getOrLoad((
      query,
      cursor,
    ), () => _remote.list(query, cursor: cursor));
  }, logger: _logger);

  @override
  Future<Result<MarketDetail>> detail(String ticker, {bool refresh = false}) =>
      ErrorMapper.guard(() {
        if (refresh) _details.remove(ticker);
        return _details.getOrLoad(ticker, () => _remote.detail(ticker));
      }, logger: _logger);

  @override
  Future<Result<CandleSeries>> candles(
    String ticker,
    CandleRange range, {
    bool refresh = false,
  }) => ErrorMapper.guard(() {
    if (refresh) _candles.remove((ticker, range));
    return _candles.getOrLoad((
      ticker,
      range,
    ), () => _remote.candles(ticker, range));
  }, logger: _logger);

  @override
  Future<Result<Orderbook>> orderbook(String ticker) =>
      ErrorMapper.guard(() => _remote.orderbook(ticker), logger: _logger);

  void _clear() {
    _pages.clear();
    _details.clear();
    _candles.clear();
  }

  /// Stops listening to the session. For tests; the app keeps one for life.
  Future<void> dispose() => _subscription.cancel();
}

import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/models/candle.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/market_page.dart';
import 'package:foresight/data/models/market_query.dart';
import 'package:foresight/data/models/orderbook.dart';

/// Market data, display only. `refresh: true` skips the cache.
abstract interface class MarketRepository {
  /// One page of [query]; [cursor] is the previous page's `nextCursor`.
  /// Refreshing the first page forgets every cached page of [query].
  Future<Result<MarketPage>> list(
    MarketQuery query, {
    String? cursor,
    bool refresh = false,
  });

  Future<Result<MarketDetail>> detail(String ticker, {bool refresh = false});

  Future<Result<CandleSeries>> candles(
    String ticker,
    CandleRange range, {
    bool refresh = false,
  });

  /// The book and its implied asks, never cached: the trade sheet polls it.
  Future<Result<Orderbook>> orderbook(String ticker);
}

import 'package:foresight/core/errors/app_exception.dart';
import 'package:foresight/core/network/api_client.dart';
import 'package:foresight/core/network/api_endpoints.dart';
import 'package:foresight/core/utils/validators.dart';
import 'package:foresight/data/models/candle.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/market_page.dart';
import 'package:foresight/data/models/market_query.dart';
import 'package:foresight/data/models/orderbook.dart';

/// `GET /markets`, `GET /markets/{ticker}`, its candles and its orderbook. Throws
/// [AppException]s and [FormatException]s; the repository maps them.
final class MarketsRemoteDataSource {
  const MarketsRemoteDataSource(this._api);

  final ApiClient _api;

  Future<MarketPage> list(MarketQuery query, {String? cursor}) async =>
      MarketPage.fromJson(
        await _api.get(
          ApiEndpoints.markets,
          query: query.queryParameters(cursor: cursor),
        ),
      );

  Future<MarketDetail> detail(String ticker) async {
    _check(ticker);
    final detail = MarketDetail.fromJson(
      await _api.get(ApiEndpoints.market(ticker)),
    );
    if (detail.market.ticker != ticker) {
      throw const FormatException('ticker does not match the request');
    }
    return detail;
  }

  Future<CandleSeries> candles(String ticker, CandleRange range) async {
    _check(ticker);
    final series = CandleSeries.fromJson(
      await _api.get(
        ApiEndpoints.candles(ticker),
        query: <String, Object?>{'range': range.apiValue},
      ),
    );
    if (series.ticker != ticker || series.range != range) {
      throw const FormatException('candles do not match the request');
    }
    return series;
  }

  Future<Orderbook> orderbook(String ticker) async {
    _check(ticker);
    final book = Orderbook.fromJson(
      await _api.get(ApiEndpoints.orderbook(ticker)),
    );
    if (book.ticker != ticker) {
      throw const FormatException('ticker does not match the request');
    }
    return book;
  }

  /// No ticker outside the server's pattern ever reaches a request path: it
  /// cannot name a market, so it is not found.
  static void _check(String ticker) {
    if (!Validators.isMarketTicker(ticker)) throw const NotFoundException();
  }
}

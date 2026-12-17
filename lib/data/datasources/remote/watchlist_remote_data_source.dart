import 'package:foresight/core/errors/app_exception.dart';
import 'package:foresight/core/network/api_client.dart';
import 'package:foresight/core/network/api_endpoints.dart';
import 'package:foresight/core/utils/validators.dart';
import 'package:foresight/data/models/json_reader.dart';

/// Private saved markets. Saving never subscribes the user to alerts.
final class WatchlistRemoteDataSource {
  const WatchlistRemoteDataSource(this._api);
  final ApiClient _api;

  Future<List<String>> list() async {
    final response = JsonReader.of(
      await _api.get(ApiEndpoints.watchlist),
      'watchlist',
    );
    final seen = <String>{};
    return response.list('tickers', (item) {
      if (item is! String ||
          !Validators.isMarketTicker(item) ||
          !seen.add(item)) {
        throw const FormatException('Invalid watchlist entry');
      }
      return item;
    });
  }

  Future<void> add(String ticker) async {
    await _api.put(_path(ticker));
  }

  Future<void> remove(String ticker) async {
    await _api.delete(_path(ticker));
  }

  static String _path(String ticker) {
    if (!Validators.isMarketTicker(ticker)) {
      throw const ValidationException(fields: {'ticker'});
    }
    return ApiEndpoints.watch(ticker);
  }
}

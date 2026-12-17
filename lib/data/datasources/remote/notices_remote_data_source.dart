import 'package:foresight/core/errors/app_exception.dart';
import 'package:foresight/core/network/api_client.dart';
import 'package:foresight/core/network/api_endpoints.dart';
import 'package:foresight/data/models/alert.dart';
import 'package:foresight/data/models/json_reader.dart';
import 'package:foresight/data/models/market_notice.dart';

final class NoticesRemoteDataSource {
  const NoticesRemoteDataSource(this._api);
  final ApiClient _api;
  Future<List<MarketNotice>> list() async {
    final body = await _api.get(ApiEndpoints.notifications);
    return JsonReader.of(
      body,
      'notifications',
    ).list('items', MarketNotice.fromJson);
  }

  Future<void> markRead(String id) async {
    if (!Alert.isId(id)) {
      throw const ValidationException(fields: {'id'});
    }
    await _api.put(ApiEndpoints.readNotification(id));
  }
}

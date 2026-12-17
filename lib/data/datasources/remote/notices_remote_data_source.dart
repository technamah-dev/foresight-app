import 'package:foresight/core/errors/app_exception.dart';
import 'package:foresight/core/network/api_client.dart';
import 'package:foresight/core/network/api_endpoints.dart';
import 'package:foresight/data/models/alert.dart';
import 'package:foresight/data/models/json_reader.dart';
import 'package:foresight/data/models/market_notice.dart';

final class NoticesRemoteDataSource {
  const NoticesRemoteDataSource(this._api);
  final ApiClient _api;
  Future<NoticeFeed> list() async {
    final body = await _api.get(ApiEndpoints.notifications);
    final reader = JsonReader.of(body, 'notifications');
    return (
      items: reader.list('items', MarketNotice.fromJson),
      pushPaused: reader.required<bool>('pushPaused'),
    );
  }

  Future<void> markRead(String id) async {
    if (!Alert.isId(id)) {
      throw const ValidationException(fields: {'id'});
    }
    await _api.put(ApiEndpoints.readNotification(id));
  }

  Future<void> markBatch(List<String> ids) async {
    if (ids.isEmpty || ids.length > 100 || !ids.every(Alert.isId)) {
      throw const ValidationException(fields: {'ids'});
    }
    await _api.put(ApiEndpoints.readNotices, body: {'ids': ids});
  }

  Future<void> setPushPaused({required bool paused}) async {
    await _api.put(ApiEndpoints.pushPreference, body: {'paused': paused});
  }
}

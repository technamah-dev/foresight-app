import 'package:foresight/core/errors/app_exception.dart';
import 'package:foresight/core/network/api_client.dart';
import 'package:foresight/core/network/api_endpoints.dart';
import 'package:foresight/data/models/alert.dart';
import 'package:foresight/data/models/device.dart';

/// `/alerts` and `/devices` (Sprint 5 spec §3). Throws [AppException]s and
/// [FormatException]s; the repository maps them. Nothing invalid is sent.
final class AlertsRemoteDataSource {
  const AlertsRemoteDataSource(this._api);

  final ApiClient _api;

  Future<List<Alert>> alerts() async =>
      Alert.listFromJson(await _api.get(ApiEndpoints.alerts));

  /// The answer must be the alert that was asked for.
  Future<Alert> create(NewAlert alert) async {
    if (!alert.isValid) {
      throw const ValidationException(fields: <String>{'alert'});
    }
    final created = Alert.fromJson(
      await _api.post(ApiEndpoints.alerts, body: alert.toJson()),
    );
    if (created.ticker != alert.ticker ||
        created.type != alert.type ||
        created.threshold != alert.threshold) {
      throw const FormatException('the alert does not match the request');
    }
    return created;
  }

  /// An alert that is already gone counts as deleted.
  Future<void> delete(String id) async {
    if (!Alert.isId(id)) {
      throw const ValidationException(fields: <String>{'id'});
    }
    try {
      await _api.delete(ApiEndpoints.alert(id));
    } on NotFoundException {
      return;
    }
  }

  Future<void> registerDevice({
    required String token,
    required DevicePlatform platform,
  }) async {
    if (!PushToken.isValid(token)) {
      throw const ValidationException(fields: <String>{'token'});
    }
    await _api.post(
      ApiEndpoints.devices,
      body: <String, Object?>{'token': token, 'platform': platform.name},
    );
  }
}

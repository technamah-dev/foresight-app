import 'package:foresight/core/errors/app_exception.dart';
import 'package:foresight/core/network/api_client.dart';
import 'package:foresight/core/network/api_endpoints.dart';
import 'package:foresight/data/models/limits.dart';

/// `/limits` (Sprint 5 spec §3).
final class LimitsRemoteDataSource {
  const LimitsRemoteDataSource(this._api);

  final ApiClient _api;

  Future<Limits> limits() async =>
      Limits.fromJson(await _api.get(ApiEndpoints.limits));

  /// Null turns reminders off. The answer must hold what was saved.
  Future<Limits> setReminder(int? minutes) async {
    if (minutes != null && (minutes < 1 || minutes > Limits.maxMinutes)) {
      throw const ValidationException(
        fields: <String>{'sessionReminderMinutes'},
      );
    }
    final limits = Limits.fromJson(
      await _api.put(ApiEndpoints.limits, body: Limits.reminderBody(minutes)),
    );
    if (limits.sessionReminderMinutes != minutes) {
      throw const FormatException('the reminder does not match the request');
    }
    return limits;
  }
}

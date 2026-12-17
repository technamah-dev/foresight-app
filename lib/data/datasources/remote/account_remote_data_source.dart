import 'package:foresight/core/errors/app_exception.dart';
import 'package:foresight/core/network/api_client.dart';
import 'package:foresight/core/network/api_endpoints.dart';
import 'package:foresight/data/models/account.dart';
import 'package:foresight/data/models/json_reader.dart';

/// The signed-in user's account. Throws `AppException` from the client, or
/// `FormatException` for a bad answer.
final class AccountRemoteDataSource {
  const AccountRemoteDataSource(this._api);

  final ApiClient _api;

  Future<Account> me() async =>
      Account.fromJson(await _api.get(ApiEndpoints.me));

  Future<int> otherSessions() async {
    final json = await _api.get(ApiEndpoints.otherSessions);
    final count = JsonReader.of(
      json,
      'sessions',
    ).required<int>('otherSessions');
    if (count < 0) throw const FormatException('Invalid session count');
    return count;
  }

  Future<void> endOtherSessions() async {
    final json = await _api.delete(ApiEndpoints.otherSessions);
    if (JsonReader.of(json, 'sessions').required<int>('otherSessions') != 0) {
      throw const FormatException('Session sign-out not confirmed');
    }
  }

  /// The server checks the minimum age for the user's region and answers 422
  /// with field `dateOfBirth` when it is not met.
  Future<void> setDateOfBirth(DateTime dateOfBirth) => _api.patch(
    ApiEndpoints.me,
    body: <String, Object?>{'dateOfBirth': _isoDate(dateOfBirth)},
  );

  Future<void> requestRealMoneyNotification() => _api.patch(
    ApiEndpoints.me,
    body: const <String, Object?>{'notifyRealMoney': true},
  );

  /// Only the version is sent; the server stamps the time.
  Future<Disclosures> acceptDisclosures(String version) async {
    final json = await _api.post(
      ApiEndpoints.consents,
      body: <String, Object?>{'kind': 'risk_disclosure', 'version': version},
    );
    return Disclosures.fromJson(JsonReader.of(json, 'consents')['disclosures']);
  }

  Future<void> requestDeletionCode() =>
      _api.post(ApiEndpoints.deletionCode, body: const <String, Object?>{});
  Future<void> deleteAccount(String code) =>
      _api.delete(ApiEndpoints.me, body: <String, Object?>{'code': code});

  /// Sends the name as [DisplayName.normalize] leaves it; the server may
  /// still refuse it (`invalid_display_name`).
  Future<Account> updateDisplayName(String name) async {
    final normalized = DisplayName.normalize(name);
    if (normalized == null) {
      throw const ValidationException(fields: <String>{'displayName'});
    }
    return Account.fromJson(
      await _api.patch(
        ApiEndpoints.me,
        body: <String, Object?>{'displayName': normalized},
      ),
    );
  }

  static String _isoDate(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}

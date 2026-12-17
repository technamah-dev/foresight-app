import 'package:foresight/core/errors/app_exception.dart';
import 'package:foresight/core/network/api_client.dart';
import 'package:foresight/core/network/api_endpoints.dart';
import 'package:foresight/data/models/referrals.dart';

/// `/referrals` and `/leaderboard/friends` (Sprint 5 spec §3).
final class ReferralsRemoteDataSource {
  const ReferralsRemoteDataSource(this._api);

  final ApiClient _api;

  Future<ReferralSummary> summary() async =>
      ReferralSummary.fromJson(await _api.get(ApiEndpoints.referrals));

  Future<ReferralSummary> replaceCode(String currentCode) async {
    if (!ReferralCode.isValid(currentCode)) {
      throw const ValidationException(fields: {'currentCode'});
    }
    final result = ReferralSummary.fromJson(
      await _api.put(
        ApiEndpoints.replaceInvite,
        body: {'currentCode': currentCode},
      ),
    );
    if (result.code == currentCode) {
      throw const FormatException('Invite code did not change');
    }
    return result;
  }

  Future<Leaderboard> leaderboard() async =>
      Leaderboard.fromJson(await _api.get(ApiEndpoints.friendsLeaderboard));

  Future<Leaderboard> setSharing({required bool sharing}) async {
    final result = Leaderboard.fromJson(
      await _api.put(ApiEndpoints.friendSharing, body: {'sharing': sharing}),
    );
    if (result.sharing != sharing) {
      throw const FormatException('unconfirmed sharing preference');
    }
    return result;
  }

  /// [code] is a friend's code, already normalized.
  Future<void> redeem(String code) async {
    if (!ReferralCode.isValid(code)) {
      throw const ValidationException(fields: <String>{'code'});
    }
    await _api.post(
      ApiEndpoints.redeemReferral,
      body: <String, Object?>{'code': code},
    );
  }
}

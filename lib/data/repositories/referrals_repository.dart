import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/models/referrals.dart';

/// Invite friends and the friends leaderboard (Sprint 5 spec §3).
abstract interface class ReferralsRepository {
  Future<Result<ReferralSummary>> summary();

  Future<Result<ReferralSummary>> replaceCode(String currentCode);

  Future<Result<Leaderboard>> leaderboard();

  Future<Result<Leaderboard>> setSharing({required bool sharing});

  /// `RefusedFailure` for a code that does not work, the user's own, or a
  /// second one.
  Future<Result<void>> redeem(String code);
}

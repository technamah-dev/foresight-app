import 'package:foresight/core/services/session_service.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/models/referrals.dart';
import 'package:foresight/data/repositories/referrals_repository.dart';

/// Dev fixtures show a shared board only after this session opts in.
final class MockReferrals implements ReferralsRepository {
  MockReferrals(this._session, this._samples);
  final TokenProvider _session;
  final ReferralsRepository _samples;
  int? _sharedGeneration;
  static const _private = Ok<Leaderboard>(Leaderboard([]));

  @override
  Future<Result<ReferralSummary>> summary() => _samples.summary();

  @override
  Future<Result<void>> redeem(String code) => _samples.redeem(code);

  @override
  Future<Result<Leaderboard>> leaderboard() async {
    if (_sharedGeneration != _session.sessionGeneration) return _private;
    final result = await _samples.leaderboard();
    return _sharedGeneration == _session.sessionGeneration ? result : _private;
  }

  @override
  Future<Result<Leaderboard>> setSharing({required bool sharing}) async {
    if (!sharing) {
      _sharedGeneration = null;
      return _private;
    }
    final generation = _session.sessionGeneration;
    final result = await _samples.leaderboard();
    if (generation != _session.sessionGeneration) return _private;
    if (result is Ok<Leaderboard>) _sharedGeneration = generation;
    return result;
  }
}

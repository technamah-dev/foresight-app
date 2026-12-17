import 'package:foresight/core/errors/app_exception.dart';
import 'package:foresight/core/errors/app_failure.dart';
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

  int? _codeGeneration;
  final Set<String> _retired = {};
  ReferralSummary? _replacement;

  @override
  Future<Result<ReferralSummary>> summary() async {
    if (_codeGeneration != _session.sessionGeneration) {
      _codeGeneration = _session.sessionGeneration;
      _retired.clear();
      _replacement = null;
    }
    final replacement = _replacement;
    if (replacement != null) return Ok(replacement);
    return await _samples.summary();
  }

  @override
  Future<Result<ReferralSummary>> replaceCode(String currentCode) async {
    final generation = _session.sessionGeneration;
    final result = await summary();
    if (generation != _session.sessionGeneration) return await summary();
    if (result case Ok(:final value)) {
      if ((_replacement ?? value).code != currentCode) return await summary();
      _retired.add(currentCode);
      final next = ReferralSummary(
        code: 'DEMO${_retired.length.toString().padLeft(4, '0')}',
        joinedCount: value.joinedCount,
        rewardNote: value.rewardNote,
      );
      _replacement = next;
      return Ok(next);
    }
    return result;
  }

  @override
  Future<Result<void>> redeem(String code) async {
    if (_session.sessionGeneration == _codeGeneration &&
        _retired.contains(code)) {
      return Err(RefusedFailure(Refusal.invalidCode));
    }
    return await _samples.redeem(code);
  }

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

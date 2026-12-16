import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/models/ai_brief.dart';
import 'package:foresight/data/models/alert.dart';
import 'package:foresight/data/models/device.dart';
import 'package:foresight/data/models/limits.dart';
import 'package:foresight/data/models/referrals.dart';
import 'package:foresight/data/repositories/ai_brief_repository.dart';
import 'package:foresight/data/repositories/alerts_repository.dart';
import 'package:foresight/data/repositories/limits_repository.dart';
import 'package:foresight/data/repositories/referrals_repository.dart';

/// Answers with [failure] when it is set, else with the value given.
Result<T> _answer<T>(AppFailure? failure, T value) =>
    failure == null ? Ok<T>(value) : Err<T>(failure);

/// An [AlertsRepository] that keeps alerts in memory and records calls.
class FakeAlertsRepository implements AlertsRepository {
  FakeAlertsRepository([List<Alert>? alerts]) : stored = <Alert>[...?alerts];

  final List<Alert> stored;
  final List<String> calls = <String>[];
  final List<({String token, DevicePlatform platform})> devices =
      <({String token, DevicePlatform platform})>[];

  /// Set to fail the next calls of that kind.
  AppFailure? listFailure;
  AppFailure? createFailure;
  AppFailure? deleteFailure;
  AppFailure? registerFailure;
  var _next = 0;

  @override
  Future<Result<List<Alert>>> alerts() async {
    calls.add('alerts');
    return _answer(listFailure, List<Alert>.unmodifiable(stored));
  }

  @override
  Future<Result<Alert>> create(NewAlert alert) async {
    calls.add('create ${alert.ticker} ${alert.type.wire}');
    final created = Alert(
      id: 'alr_fake_${_next++}',
      ticker: alert.ticker,
      type: alert.type,
      threshold: alert.threshold,
      createdAt: DateTime.utc(2026, 12, 12),
    );
    final result = _answer(createFailure, created);
    if (result is Ok<Alert>) stored.add(created);
    return result;
  }

  @override
  Future<Result<void>> delete(String id) async {
    calls.add('delete $id');
    final result = _answer<void>(deleteFailure, null);
    if (result is Ok<void>) stored.removeWhere((alert) => alert.id == id);
    return result;
  }

  @override
  Future<Result<void>> registerDevice({
    required String token,
    required DevicePlatform platform,
  }) async {
    calls.add('register');
    final result = _answer<void>(registerFailure, null);
    if (result is Ok<void>) devices.add((token: token, platform: platform));
    return result;
  }
}

/// An [AiBriefRepository] with a settable answer.
class FakeAiBriefRepository implements AiBriefRepository {
  FakeAiBriefRepository([this.result]);

  Result<AiBrief>? result;
  final List<String> requested = <String>[];

  @override
  Future<Result<AiBrief>> brief(String ticker) async {
    requested.add(ticker);
    return result ?? const Err<AiBrief>(NotFoundFailure());
  }
}

/// A [ReferralsRepository] with settable answers.
class FakeReferralsRepository implements ReferralsRepository {
  FakeReferralsRepository({this.summaryResult, this.boardResult});

  Result<ReferralSummary>? summaryResult;
  Result<Leaderboard>? boardResult;
  AppFailure? redeemFailure;
  AppFailure? replaceFailure;
  final List<String> replacements = [];
  @override
  Future<Result<ReferralSummary>> replaceCode(String currentCode) async {
    replacements.add(currentCode);
    if (replaceFailure case final failure?) return Err(failure);
    return summaryResult = const Ok(
      ReferralSummary(code: 'NEWCODE7', joinedCount: 0),
    );
  }

  AppFailure? sharingFailure;
  @override
  Future<Result<Leaderboard>> setSharing({required bool sharing}) async {
    if (sharingFailure case final failure?) return Err(failure);
    return boardResult = Ok(Leaderboard(const [], sharing: sharing));
  }

  final List<String> redeemed = <String>[];

  @override
  Future<Result<ReferralSummary>> summary() async =>
      summaryResult ??
      const Ok<ReferralSummary>(
        ReferralSummary(code: 'SAMPLE7', joinedCount: 0),
      );

  @override
  Future<Result<Leaderboard>> leaderboard() async =>
      boardResult ?? const Ok<Leaderboard>(Leaderboard(<LeaderboardEntry>[]));

  @override
  Future<Result<void>> redeem(String code) async {
    redeemed.add(code);
    return _answer<void>(redeemFailure, null);
  }
}

/// A [LimitsRepository] that keeps the limits in memory.
class FakeLimitsRepository implements LimitsRepository {
  FakeLimitsRepository([Limits? limits])
    : stored = limits ?? const Limits(reminderOptions: <int>[15, 30, 60]);

  Limits stored;
  AppFailure? readFailure;
  AppFailure? saveFailure;
  final List<int?> saved = <int?>[];

  @override
  Future<Result<Limits>> limits() async => _answer(readFailure, stored);

  @override
  Future<Result<Limits>> setReminder(int? minutes) async {
    saved.add(minutes);
    final result = _answer(
      saveFailure,
      Limits(
        sessionReminderMinutes: minutes,
        reminderOptions: stored.reminderOptions,
      ),
    );
    if (result case Ok<Limits>(:final value)) stored = value;
    return result;
  }
}

/// The Sprint 5 repositories: each maps its data source's errors to
/// failures and caches nothing, since every screen reads afresh on open.
library;

import 'package:foresight/core/errors/error_mapper.dart';
import 'package:foresight/core/utils/logger.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/datasources/remote/ai_brief_remote_data_source.dart';
import 'package:foresight/data/datasources/remote/alerts_remote_data_source.dart';
import 'package:foresight/data/datasources/remote/limits_remote_data_source.dart';
import 'package:foresight/data/datasources/remote/referrals_remote_data_source.dart';
import 'package:foresight/data/models/ai_brief.dart';
import 'package:foresight/data/models/alert.dart';
import 'package:foresight/data/models/device.dart';
import 'package:foresight/data/models/limits.dart';
import 'package:foresight/data/models/referrals.dart';
import 'package:foresight/data/repositories/ai_brief_repository.dart';
import 'package:foresight/data/repositories/alerts_repository.dart';
import 'package:foresight/data/repositories/limits_repository.dart';
import 'package:foresight/data/repositories/referrals_repository.dart';

final class AlertsRepositoryImpl implements AlertsRepository {
  const AlertsRepositoryImpl({
    required this._remote,
    this._logger = const SilentLogger(),
  });

  final AlertsRemoteDataSource _remote;
  final AppLogger _logger;

  @override
  Future<Result<List<Alert>>> alerts() =>
      ErrorMapper.guard(_remote.alerts, logger: _logger);

  @override
  Future<Result<Alert>> create(NewAlert alert) =>
      ErrorMapper.guard(() => _remote.create(alert), logger: _logger);

  @override
  Future<Result<void>> delete(String id) =>
      ErrorMapper.guard(() => _remote.delete(id), logger: _logger);

  @override
  Future<Result<void>> registerDevice({
    required String token,
    required DevicePlatform platform,
  }) => ErrorMapper.guard(
    () => _remote.registerDevice(token: token, platform: platform),
    logger: _logger,
  );
}

final class AiBriefRepositoryImpl implements AiBriefRepository {
  const AiBriefRepositoryImpl({
    required this._remote,
    this._logger = const SilentLogger(),
  });

  final AiBriefRemoteDataSource _remote;
  final AppLogger _logger;

  @override
  Future<Result<AiBrief>> brief(String ticker) =>
      ErrorMapper.guard(() => _remote.brief(ticker), logger: _logger);
}

final class ReferralsRepositoryImpl implements ReferralsRepository {
  const ReferralsRepositoryImpl({
    required this._remote,
    this._logger = const SilentLogger(),
  });

  final ReferralsRemoteDataSource _remote;
  final AppLogger _logger;

  @override
  Future<Result<ReferralSummary>> summary() =>
      ErrorMapper.guard(_remote.summary, logger: _logger);

  @override
  Future<Result<ReferralSummary>> replaceCode(String currentCode) =>
      ErrorMapper.guard(
        () => _remote.replaceCode(currentCode),
        logger: _logger,
      );

  @override
  Future<Result<Leaderboard>> leaderboard() =>
      ErrorMapper.guard(_remote.leaderboard, logger: _logger);

  @override
  Future<Result<Leaderboard>> setSharing({required bool sharing}) =>
      ErrorMapper.guard(
        () => _remote.setSharing(sharing: sharing),
        logger: _logger,
      );

  @override
  Future<Result<void>> redeem(String code) =>
      ErrorMapper.guard(() => _remote.redeem(code), logger: _logger);
}

final class LimitsRepositoryImpl implements LimitsRepository {
  const LimitsRepositoryImpl({
    required this._remote,
    this._logger = const SilentLogger(),
  });

  final LimitsRemoteDataSource _remote;
  final AppLogger _logger;

  @override
  Future<Result<Limits>> limits() =>
      ErrorMapper.guard(_remote.limits, logger: _logger);

  @override
  Future<Result<Limits>> setReminder(int? minutes) =>
      ErrorMapper.guard(() => _remote.setReminder(minutes), logger: _logger);
}

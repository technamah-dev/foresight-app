import 'dart:async';

import 'package:foresight/core/errors/error_mapper.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:foresight/core/utils/logger.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/ttl_cache.dart';
import 'package:foresight/data/datasources/remote/eligibility_remote_data_source.dart';
import 'package:foresight/data/models/eligibility.dart';
import 'package:foresight/data/repositories/eligibility_repository.dart';

final class EligibilityRepositoryImpl implements EligibilityRepository {
  EligibilityRepositoryImpl({
    required this._remote,
    required Stream<SessionEvent> sessionEvents,
    DateTime Function()? now,
    this._logger = const SilentLogger(),
  }) : _cache = TtlCache<Eligibility>(ttl: cacheTtl, now: now) {
    _subscription = sessionEvents.listen((_) => _cache.clear());
  }

  static const cacheTtl = Duration(minutes: 1);

  final EligibilityRemoteDataSource _remote;
  final AppLogger _logger;
  final TtlCache<Eligibility> _cache;
  late final StreamSubscription<SessionEvent> _subscription;

  @override
  Future<Result<Eligibility>> check() =>
      ErrorMapper.guard(() => _cache.getOrLoad(_remote.check), logger: _logger);

  /// Stops listening to the session. For tests; the app keeps one for life.
  Future<void> dispose() => _subscription.cancel();
}

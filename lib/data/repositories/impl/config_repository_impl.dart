import 'dart:async';

import 'package:foresight/core/config/feature_flags.dart';
import 'package:foresight/core/errors/error_mapper.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:foresight/core/utils/logger.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/ttl_cache.dart';
import 'package:foresight/data/datasources/remote/config_remote_data_source.dart';
import 'package:foresight/data/models/app_config.dart';
import 'package:foresight/data/repositories/config_repository.dart';

final class ConfigRepositoryImpl implements ConfigRepository {
  ConfigRepositoryImpl({
    required this._remote,
    required this._featureFlags,
    required Stream<SessionEvent> sessionEvents,
    DateTime Function()? now,
    this._logger = const SilentLogger(),
  }) : _cache = TtlCache<AppConfig>(ttl: cacheTtl, now: now) {
    _subscription = sessionEvents.listen((_) {
      _cache.clear();
      _featureFlags.remote = const FeatureFlags();
    });
  }

  static const cacheTtl = Duration(minutes: 10);

  final ConfigRemoteDataSource _remote;
  final FeatureFlagService _featureFlags;
  final AppLogger _logger;
  final TtlCache<AppConfig> _cache;
  late final StreamSubscription<SessionEvent> _subscription;

  @override
  Future<Result<AppConfig>> load({bool refresh = false}) =>
      ErrorMapper.guard(() async {
        if (refresh) _cache.clear();
        final config = await _cache.getOrLoad(_remote.load);
        // The build guard still applies: see FeatureFlagService.isEnabled.
        if (config.requiresUpdate()) _featureFlags.updateRequired.value = true;
        if (identical(_cache.value, config)) {
          _featureFlags.remote = config.featureFlags;
        }
        return config;
      }, logger: _logger);

  /// Stops listening to the session. For tests; the app keeps one for life.
  Future<void> dispose() => _subscription.cancel();
}

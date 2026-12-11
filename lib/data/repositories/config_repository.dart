import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/models/app_config.dart';

abstract interface class ConfigRepository {
  /// The server configuration, kept for ten minutes unless [refresh] asks
  /// for it again. Loading it also applies its feature flags.
  Future<Result<AppConfig>> load({bool refresh = false});
}

import 'package:foresight/core/network/api_client.dart';
import 'package:foresight/core/network/api_endpoints.dart';
import 'package:foresight/data/models/app_config.dart';

/// Public server configuration; sent without an access token.
final class ConfigRemoteDataSource {
  const ConfigRemoteDataSource(this._api);

  final ApiClient _api;

  Future<AppConfig> load() async => AppConfig.fromJson(
    await _api.get(ApiEndpoints.config, authenticated: false),
  );
}

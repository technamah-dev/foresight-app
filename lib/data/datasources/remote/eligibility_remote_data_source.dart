import 'package:foresight/core/network/api_client.dart';
import 'package:foresight/core/network/api_endpoints.dart';
import 'package:foresight/data/models/eligibility.dart';

/// The server's region check. Phase 1 sends no device location: the server
/// uses the connection's IP address.
// TODO(sprint-6): coarse device location, with consent, for the Phase 2
// eligibility gate.
final class EligibilityRemoteDataSource {
  const EligibilityRemoteDataSource(this._api);

  final ApiClient _api;

  Future<Eligibility> check() async => Eligibility.fromJson(
    await _api.post(
      ApiEndpoints.eligibilityCheck,
      body: const <String, Object?>{},
    ),
  );
}

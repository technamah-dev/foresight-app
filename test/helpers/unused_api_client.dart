import 'package:foresight/core/network/api_client.dart';

/// An [ApiClient] for tests that must not reach the API: every call throws
/// a [StateError] naming the request.
class UnusedApiClient implements ApiClient {
  const UnusedApiClient();

  Never _unexpected(String method, String path) =>
      throw StateError('unexpected API call: $method $path');

  @override
  Future<Object?> get(
    String path, {
    Map<String, Object?> query = const <String, Object?>{},
    bool authenticated = true,
  }) async => _unexpected('GET', path);

  @override
  Future<Object?> post(
    String path, {
    Object? body,
    String? idempotencyKey,
    bool authenticated = true,
  }) async => _unexpected('POST', path);

  @override
  Future<Object?> put(
    String path, {
    Object? body,
    bool authenticated = true,
  }) async => _unexpected('PUT', path);

  @override
  Future<Object?> patch(
    String path, {
    Object? body,
    bool authenticated = true,
  }) async => _unexpected('PATCH', path);

  @override
  Future<Object?> delete(
    String path, {
    Object? body,
    bool authenticated = true,
  }) async => _unexpected('DELETE', path);
}

import 'package:foresight/core/network/api_client.dart';

/// One call made to a [RecordingApiClient].
typedef ApiCall = ({
  String method,
  String path,
  Object? body,
  Map<String, Object?> query,
  bool authenticated,
  String? idempotencyKey,
});

/// An [ApiClient] that records every call and answers with [respond], which
/// may throw to simulate a failure.
class RecordingApiClient implements ApiClient {
  RecordingApiClient([Object? Function(ApiCall call)? respond])
    : respond = respond ?? ((_) => null);

  Object? Function(ApiCall call) respond;
  final List<ApiCall> calls = <ApiCall>[];

  Future<Object?> _record(
    String method,
    String path, {
    Object? body,
    Map<String, Object?> query = const <String, Object?>{},
    bool authenticated = true,
    String? idempotencyKey,
  }) async {
    final call = (
      method: method,
      path: path,
      body: body,
      query: query,
      authenticated: authenticated,
      idempotencyKey: idempotencyKey,
    );
    calls.add(call);
    return respond(call);
  }

  @override
  Future<Object?> get(
    String path, {
    Map<String, Object?> query = const <String, Object?>{},
    bool authenticated = true,
  }) => _record('GET', path, query: query, authenticated: authenticated);

  @override
  Future<Object?> post(
    String path, {
    Object? body,
    String? idempotencyKey,
    bool authenticated = true,
  }) => _record(
    'POST',
    path,
    body: body,
    authenticated: authenticated,
    idempotencyKey: idempotencyKey,
  );

  @override
  Future<Object?> put(String path, {Object? body, bool authenticated = true}) =>
      _record('PUT', path, body: body, authenticated: authenticated);

  @override
  Future<Object?> patch(
    String path, {
    Object? body,
    bool authenticated = true,
  }) => _record('PATCH', path, body: body, authenticated: authenticated);

  @override
  Future<Object?> delete(
    String path, {
    Object? body,
    bool authenticated = true,
  }) => _record('DELETE', path, body: body, authenticated: authenticated);
}

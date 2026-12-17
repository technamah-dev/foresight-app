import 'package:dio/dio.dart';
import 'package:foresight/core/errors/app_exception.dart';
import 'package:foresight/core/errors/error_mapper.dart';
import 'package:foresight/core/network/connection_monitor.dart';

/// The only way feature code talks to our backend (never to a partner).
///
/// Paths start with '/' and are relative to `Env.apiBaseUrl` (which ends in
/// /v1); use the constants in `ApiEndpoints`. Every method returns the decoded
/// JSON body (a Map, a List or null for an empty body) and throws only an
/// `AppException`.
abstract interface class ApiClient {
  Future<Object?> get(
    String path, {
    Map<String, Object?> query = const <String, Object?>{},
    bool authenticated = true,
  });

  /// Pass [idempotencyKey] (UUID v4) for every state-changing intent such as
  /// a practice order; it is sent as the Idempotency-Key header and makes the
  /// request safe to retry.
  Future<Object?> post(
    String path, {
    Object? body,
    String? idempotencyKey,
    bool authenticated = true,
  });

  Future<Object?> put(String path, {Object? body, bool authenticated = true});

  Future<Object?> patch(String path, {Object? body, bool authenticated = true});

  Future<Object?> delete(
    String path, {
    Object? body,
    bool authenticated = true,
  });
}

/// Header names shared by the interceptors.
abstract final class ApiHeaders {
  static const authorization = 'Authorization';
  static const requestId = 'X-Request-Id';
  static const idempotencyKey = 'Idempotency-Key';
  static const appCheck = 'X-Firebase-AppCheck';
  static const retryAfter = 'Retry-After';
}

/// Keys in Dio's `RequestOptions.extra` shared by the interceptors.
abstract final class ApiExtras {
  /// true: send without the access token (token endpoints, public config).
  static const skipAuth = 'foresight.skip_auth';

  /// Set by the auth interceptor on its single retry after a refresh.
  static const authRetried = 'foresight.auth_retried';

  /// Number of retries the retry interceptor has made so far.
  static const retryAttempt = 'foresight.retry_attempt';
}

/// [ApiClient] over a Dio instance built by `DioFactory.createApiDio`.
final class DioApiClient implements ApiClient {
  DioApiClient(this._dio, {this._connection});

  final Dio _dio;

  /// Told whether each request reached the backend (Sprint 18 spec T0).
  final ConnectionMonitor? _connection;

  @override
  Future<Object?> get(
    String path, {
    Map<String, Object?> query = const <String, Object?>{},
    bool authenticated = true,
  }) => _send(
    () => _dio.get<Object?>(
      path,
      queryParameters: _withoutNulls(query),
      options: _options(authenticated: authenticated),
    ),
  );

  @override
  Future<Object?> post(
    String path, {
    Object? body,
    String? idempotencyKey,
    bool authenticated = true,
  }) => _send(
    () => _dio.post<Object?>(
      path,
      data: body,
      options: _options(
        authenticated: authenticated,
        idempotencyKey: idempotencyKey,
      ),
    ),
  );

  @override
  Future<Object?> put(String path, {Object? body, bool authenticated = true}) =>
      _send(
        () => _dio.put<Object?>(
          path,
          data: body,
          options: _options(authenticated: authenticated),
        ),
      );

  @override
  Future<Object?> patch(
    String path, {
    Object? body,
    bool authenticated = true,
  }) => _send(
    () => _dio.patch<Object?>(
      path,
      data: body,
      options: _options(authenticated: authenticated),
    ),
  );

  @override
  Future<Object?> delete(
    String path, {
    Object? body,
    bool authenticated = true,
  }) => _send(
    () => _dio.delete<Object?>(
      path,
      data: body,
      options: _options(authenticated: authenticated),
    ),
  );

  Future<Object?> _send(Future<Response<Object?>> Function() request) async {
    final Response<Object?> response;
    try {
      response = await request();
    } on DioException catch (error) {
      final mapped = ErrorMapper.fromDio(error);
      if (error.response != null) {
        _connection?.reportReachable();
      } else if (mapped is NetworkException) {
        _connection?.reportUnreachable();
      }
      throw mapped;
    }
    _connection?.reportReachable();
    return switch (response.data) {
      null || '' => null,
      final Map<Object?, Object?> map => map,
      final List<Object?> list => list,
      // A body Dio did not decode as JSON, e.g. an HTML page from a captive
      // portal or a proxy. Its text is never passed on.
      _ => throw const UnknownException(),
    };
  }

  static Options _options({
    required bool authenticated,
    String? idempotencyKey,
  }) => Options(
    extra: <String, Object?>{if (!authenticated) ApiExtras.skipAuth: true},
    headers: <String, Object?>{ApiHeaders.idempotencyKey: ?idempotencyKey},
  );

  static Map<String, Object?> _withoutNulls(Map<String, Object?> query) =>
      <String, Object?>{
        for (final MapEntry(:key, :value) in query.entries) key: ?value,
      };
}

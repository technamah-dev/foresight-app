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

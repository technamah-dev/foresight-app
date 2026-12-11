import 'package:dio/dio.dart';
import 'package:foresight/core/errors/app_exception.dart';
import 'package:foresight/core/network/api_client.dart';
import 'package:foresight/core/services/session_service.dart';

/// Attaches `Authorization: Bearer <access token>`, refreshes a token that is
/// about to expire, and on a 401 refreshes once and retries once.
///
/// Single-flight refresh lives in [TokenProvider.refreshTokens], so this is a
/// plain [Interceptor]: concurrent 401s share one refresh call.
final class AuthInterceptor extends Interceptor {
  AuthInterceptor({
    required TokenProvider tokens,
    required Dio dio,
    Duration refreshLeeway = const Duration(seconds: 30),
  }) : _tokens = tokens,
       _dio = dio,
       _refreshLeeway = refreshLeeway;

  final TokenProvider _tokens;
  final Dio _dio;
  final Duration _refreshLeeway;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (_skipsAuth(options)) {
      handler.next(options);
      return;
    }
    if (_tokens.accessTokenExpiresWithin(_refreshLeeway)) {
      await _tokens.refreshTokens();
    }
    final token = _tokens.accessToken;
    if (token != null) {
      options.headers[ApiHeaders.authorization] = _bearer(token);
    } else {
      options.headers.remove(ApiHeaders.authorization);
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final options = err.requestOptions;
    final sent = options.headers[ApiHeaders.authorization];
    if (err.response?.statusCode != 401 ||
        _skipsAuth(options) ||
        sent is! String) {
      handler.next(err);
      return;
    }
    if (options.extra[ApiExtras.authRetried] == true) {
      // The retry was rejected too: no second refresh, no loop.
      handler.next(_unauthorized(err));
      return;
    }
    final current = _tokens.accessToken;
    final refreshedMeanwhile = current != null && _bearer(current) != sent;
    if (!refreshedMeanwhile && !await _tokens.refreshTokens()) {
      handler.next(_unauthorized(err));
      return;
    }
    final token = _tokens.accessToken;
    if (token == null) {
      handler.next(_unauthorized(err));
      return;
    }
    final retry = options.copyWith(
      headers: <String, Object?>{
        ...options.headers,
        ApiHeaders.authorization: _bearer(token),
      },
      extra: <String, Object?>{...options.extra, ApiExtras.authRetried: true},
    );
    try {
      handler.resolve(await _dio.fetch<Object?>(retry));
    } on DioException catch (retryError) {
      // Already went through the whole interceptor chain once.
      handler.reject(retryError);
    }
  }

  static bool _skipsAuth(RequestOptions options) =>
      options.extra[ApiExtras.skipAuth] == true;

  static String _bearer(String token) => 'Bearer $token';

  static DioException _unauthorized(DioException err) => err.copyWith(
    type: DioExceptionType.badResponse,
    error: const UnauthorizedException(),
  );
}

import 'package:dio/dio.dart';
import 'package:foresight/core/errors/app_exception.dart';
import 'package:foresight/core/errors/error_mapper.dart';
import 'package:foresight/core/network/api_client.dart';
import 'package:foresight/core/services/session_service.dart';

/// Attaches `Authorization: Bearer <access token>`, refreshes a token that is
/// about to expire, and on a 401 refreshes once and retries once.
///
/// Single-flight refresh lives in [TokenProvider.refreshTokens], so this is a
/// plain [Interceptor]: concurrent 401s share one refresh call.
final class AuthInterceptor extends Interceptor {
  AuthInterceptor({
    required this._tokens,
    required this._dio,
    this._refreshLeeway = const Duration(seconds: 30),
  });

  static const _sessionKey = 'foresight.sessionGeneration';

  static void bindSession(RequestOptions options, TokenProvider tokens) {
    if (!_skipsAuth(options)) {
      options.extra[_sessionKey] ??= tokens.sessionGeneration;
    }
  }

  bool _stale(RequestOptions options) =>
      !_skipsAuth(options) &&
      options.extra[_sessionKey] != _tokens.sessionGeneration;

  static DioException _ended(RequestOptions options) => DioException(
    requestOptions: options,
    error: const UnauthorizedException(),
  );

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
    bindSession(options, _tokens);
    if (_stale(options)) return handler.reject(_ended(options));
    if (_tokens.accessTokenExpiresWithin(_refreshLeeway)) {
      await _tokens.refreshTokens();
      if (_stale(options)) return handler.reject(_ended(options));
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
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    final options = response.requestOptions;
    if (_stale(options)) return handler.reject(_ended(options));
    handler.next(response);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final options = err.requestOptions;
    if (_stale(options)) return handler.reject(_ended(options));
    final sent = options.headers[ApiHeaders.authorization];
    if (err.response?.statusCode != 401 ||
        ErrorMapper.isIntegrityFailure(err.response) ||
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

import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:foresight/core/config/env.dart';
import 'package:foresight/core/errors/app_exception.dart';
import 'package:foresight/core/network/certificate_pinning.dart';
import 'package:foresight/core/network/interceptors/app_check_interceptor.dart';
import 'package:foresight/core/network/interceptors/auth_interceptor.dart';
import 'package:foresight/core/network/interceptors/request_id_interceptor.dart';
import 'package:foresight/core/network/interceptors/retry_interceptor.dart';
import 'package:foresight/core/security/app_check_service.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:foresight/core/utils/logger.dart';
import 'package:uuid/uuid.dart';

/// Backoff for [RetryInterceptor].
final class RetryPolicy {
  const RetryPolicy({
    this.maxRetries = 3,
    this.baseDelay = const Duration(milliseconds: 500),
    this.maxDelay = const Duration(seconds: 8),
  });

  final int maxRetries;
  final Duration baseDelay;
  final Duration maxDelay;

  /// Full jitter: random in [0, min(maxDelay, baseDelay * 2^attempt)].
  /// A Retry-After value, when present, wins (capped at maxDelay).
  Duration delayFor(
    int attempt, {
    required Random random,
    Duration? retryAfter,
  }) {
    if (retryAfter != null) {
      return retryAfter > maxDelay ? maxDelay : retryAfter;
    }
    // 2^30 times any sensible base delay is already far above maxDelay.
    final exponent = attempt.clamp(0, 30);
    final grown = baseDelay * (1 << exponent);
    final cap = grown > maxDelay ? maxDelay : grown;
    return Duration(
      microseconds: (cap.inMicroseconds * random.nextDouble()).round(),
    );
  }
}

/// Builds the two Dio instances of the app. Both talk only to our backend
/// (`Env.apiBaseUrl`), through the certificate pinner.
final class DioFactory {
  DioFactory({
    required this._env,
    required this._pinner,
    required this._appCheck,
    this._logger = const SilentLogger(),

    /// Appended after the network interceptors in this order:
    /// [RedactingLogInterceptor (debug builds only), MockApiInterceptor (mock
    /// only)].
    List<Interceptor> trailingInterceptors = const <Interceptor>[],
    @visibleForTesting this._adapter,
    this._uuid = const Uuid(),
    this._retryPolicy = const RetryPolicy(),
  }) : _trailingInterceptors = List<Interceptor>.unmodifiable(
         trailingInterceptors,
       );

  static const connectTimeout = Duration(seconds: 10);
  static const receiveTimeout = Duration(seconds: 20);
  static const sendTimeout = Duration(seconds: 20);

  final Env _env;
  final CertificatePinner _pinner;
  final AppCheckService _appCheck;
  final AppLogger _logger;
  final List<Interceptor> _trailingInterceptors;
  final HttpClientAdapter? _adapter;
  final Uuid _uuid;
  final RetryPolicy _retryPolicy;

  /// For /auth/refresh and /auth/logout: no AuthInterceptor.
  Dio createAuthDio() => _create(tokens: null);

  /// The full chain, AuthInterceptor bound to [tokens].
  Dio createApiDio(TokenProvider tokens) => _create(tokens: tokens);

  Dio _create({required TokenProvider? tokens}) {
    final dio = Dio(
      BaseOptions(
        baseUrl: _env.apiBaseUrl.toString(),
        // Never forward credentials or App Check headers via a redirect.
        followRedirects: false,
        connectTimeout: connectTimeout,
        receiveTimeout: receiveTimeout,
        sendTimeout: sendTimeout,
        // ignore: avoid_redundant_argument_values, spelled out on purpose
        responseType: ResponseType.json,
        contentType: Headers.jsonContentType,
      ),
    )..httpClientAdapter = _adapter ?? _pinner.createAdapter();
    dio.interceptors.addAll(<Interceptor>[
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final uri = options.uri;
          if (uri.scheme != 'https' ||
              uri.origin != _env.apiBaseUrl.origin ||
              uri.userInfo.isNotEmpty) {
            handler.reject(
              DioException(
                requestOptions: options,
                error: const CertificatePinningException(),
              ),
            );
            return;
          }
          // Capture the session before any asynchronous App Check lookup.
          if (tokens != null) AuthInterceptor.bindSession(options, tokens);
          handler.next(options);
        },
      ),
      RequestIdInterceptor(uuid: _uuid),
      // No backend verifies it in mock mode, and it would add a Firebase
      // round trip to every mock call.
      if (!_env.useMockData) AppCheckInterceptor(_appCheck),
      if (tokens != null) AuthInterceptor(tokens: tokens, dio: dio),
      RetryInterceptor(dio: dio, policy: _retryPolicy),
      ..._trailingInterceptors,
    ]);
    _logger.debug(
      'dio ready: ${tokens == null ? 'auth' : 'api'}, '
      'pinning ${_pinner.config.isEnforced ? 'on' : 'off'}, '
      'app check ${_env.useMockData ? 'off' : 'on'}',
    );
    return dio;
  }
}

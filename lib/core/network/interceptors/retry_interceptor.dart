import 'dart:async';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:foresight/core/errors/app_exception.dart';
import 'package:foresight/core/errors/error_mapper.dart';
import 'package:foresight/core/network/api_client.dart';
import 'package:foresight/core/network/dio_factory.dart';

/// Retries transient failures (connection errors, connect and receive
/// timeouts, 429, 5xx) with exponential backoff and full jitter, but only for
/// requests that are safe to repeat: GET, HEAD, OPTIONS, PUT and DELETE, or
/// any request carrying an `Idempotency-Key` header.
final class RetryInterceptor extends Interceptor {
  RetryInterceptor({
    required Dio dio,
    RetryPolicy policy = const RetryPolicy(),
    Future<void> Function(Duration)? delay,
    Random? random,
  }) : _dio = dio,
       _policy = policy,
       _delay = delay ?? Future<void>.delayed,
       _random = random ?? Random();

  static const _idempotentMethods = <String>{
    'GET',
    'HEAD',
    'OPTIONS',
    'PUT',
    'DELETE',
  };

  final Dio _dio;
  final RetryPolicy _policy;
  final Future<void> Function(Duration) _delay;
  final Random _random;

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final options = err.requestOptions;
    final attemptValue = options.extra[ApiExtras.retryAttempt];
    final attempt = attemptValue is int ? attemptValue : 0;
    if (attempt >= _policy.maxRetries || !_isRetryable(err)) {
      handler.next(err);
      return;
    }
    final retryAfter = ErrorMapper.parseRetryAfter(
      err.response?.headers.value(ApiHeaders.retryAfter),
    );
    await _delay(
      _policy.delayFor(attempt, retryAfter: retryAfter, random: _random),
    );
    final retry = options.copyWith(
      extra: <String, Object?>{
        ...options.extra,
        ApiExtras.retryAttempt: attempt + 1,
      },
    );
    try {
      handler.resolve(await _dio.fetch<Object?>(retry));
    } on DioException catch (retryError) {
      // The retry already went through the whole interceptor chain.
      handler.reject(retryError);
    }
  }

  bool _isRetryable(DioException err) {
    if (err.error is CertificatePinningException) return false;
    if (!_isSafeToRepeat(err.requestOptions)) return false;
    return switch (err.type) {
      DioExceptionType.connectionError ||
      DioExceptionType.connectionTimeout ||
      DioExceptionType.receiveTimeout => true,
      DioExceptionType.badResponse => _isRetryableStatus(
        err.response?.statusCode,
      ),
      _ => false,
    };
  }

  static bool _isSafeToRepeat(RequestOptions options) =>
      _idempotentMethods.contains(options.method.toUpperCase()) ||
      options.headers[ApiHeaders.idempotencyKey] != null;

  static bool _isRetryableStatus(int? status) =>
      status != null && (status == 429 || (status >= 500 && status <= 599));
}

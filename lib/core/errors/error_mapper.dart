import 'dart:io';

import 'package:dio/dio.dart';
import 'package:foresight/core/errors/app_exception.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/network/api_client.dart';
import 'package:foresight/core/utils/logger.dart';
import 'package:foresight/core/utils/result.dart';

/// Turns transport errors into [AppException] and [AppException] into
/// [AppFailure]. Nothing it returns carries server text.
abstract final class ErrorMapper {
  // Older services use 401 app_check_failed for the same integrity error.
  static bool isIntegrityFailure(Response<Object?>? response) =>
      (response?.statusCode == 401 || response?.statusCode == 403) &&
      const {
        'app_check_failed',
        integrityCheckFailedCode,
      }.contains(_errorCode(response?.data));
  static const regionNotAllowedCode = 'region_not_allowed';
  static const integrityCheckFailedCode = 'integrity_check_failed';
  static const proRequiredCode = 'pro_required';

  /// Never returns a type that carries server text.
  static AppException fromDio(DioException error) {
    final inner = error.error;
    if (inner is AppException) return inner;
    return switch (error.type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout => const RequestTimeoutException(),
      DioExceptionType.badCertificate => const CertificatePinningException(),
      DioExceptionType.connectionError => const NetworkException(),
      DioExceptionType.unknown
          when inner is SocketException ||
              inner is HandshakeException ||
              inner is TlsException =>
        const NetworkException(),
      DioExceptionType.cancel => const UnknownException(),
      DioExceptionType.badResponse => _fromResponse(error.response),
      DioExceptionType.unknown ||
      DioExceptionType.transformTimeout => const UnknownException(),
    };
  }

  /// AppException to AppFailure; anything else to [UnknownFailure].
  static AppFailure toFailure(Object error) {
    if (error is! AppException) return const UnknownFailure();
    return switch (error) {
      NetworkException() => const NetworkFailure(),
      RequestTimeoutException() => const TimeoutFailure(),
      // A pin mismatch is a network attack or a misconfiguration, never a
      // sign that the device itself is compromised.
      CertificatePinningException() => const NetworkFailure(),
      UnauthorizedException() => const UnauthorizedFailure(),
      ForbiddenRegionException() => const ForbiddenRegionFailure(),
      IntegrityException() => const IntegrityFailure(),
      RateLimitedException() => const RateLimitedFailure(),
      ValidationException() => const ValidationFailure(),
      NotFoundException() => const NotFoundFailure(),
      TradeRejectedException(:final reason) => switch (reason) {
        TradeRejection.insufficientBalance =>
          const TradeRejectedFailure.insufficientBalance(),
        TradeRejection.marketClosed =>
          const TradeRejectedFailure.marketClosed(),
        TradeRejection.noLiquidity => const TradeRejectedFailure.noLiquidity(),
      },
      ProRequiredException() => const ProRequiredFailure(),
      RefusedException(:final refusal) => RefusedFailure(refusal),
      ServerException() => const ServerFailure(),
      UnknownException() => const UnknownFailure(),
    };
  }

  /// For repositories: runs [body], returns Ok, or Err(toFailure(e)) for any
  /// thrown object. Non-AppException errors are logged as a warning with
  /// their runtimeType only.
  static Future<Result<T>> guard<T>(
    Future<T> Function() body, {
    AppLogger logger = const SilentLogger(),
  }) async {
    try {
      return Ok<T>(await body());
    } on AppException catch (error) {
      return Err<T>(toFailure(error));
    } on Object catch (error) {
      // Only the type: the message may contain server text or personal data.
      logger.warning('unexpected error: ${error.runtimeType}');
      return Err<T>(toFailure(error));
    }
  }

  static AppException _fromResponse(Response<Object?>? response) {
    final status = response?.statusCode;
    if (status == null) return const UnknownException();
    if (isIntegrityFailure(response)) return const IntegrityException();
    if (status == 401) return const UnauthorizedException();
    if (status == 403) {
      return switch (_errorCode(response?.data)) {
        regionNotAllowedCode => const ForbiddenRegionException(),
        proRequiredCode => const ProRequiredException(),
        _ => const ServerException(statusCode: 403),
      };
    }
    if (status == 404) return const NotFoundException();
    if (status == 409) {
      final code = _errorCode(response?.data);
      final rejection = TradeRejection.fromCode(code);
      if (rejection != null) return TradeRejectedException(rejection);
      final refusal = Refusal.fromCode(code);
      return refusal == null
          ? const UnknownException()
          : RefusedException(refusal);
    }
    if (status == 400 || status == 422) {
      final refusal = Refusal.fromCode(_errorCode(response?.data));
      if (refusal != null) return RefusedException(refusal);
      return ValidationException(fields: _errorFields(response?.data));
    }
    if (status == 429) {
      return RateLimitedException(
        retryAfter: parseRetryAfter(
          response?.headers.value(ApiHeaders.retryAfter),
        ),
      );
    }
    if (status >= 500 && status <= 599) {
      return ServerException(statusCode: status);
    }
    return const UnknownException();
  }

  /// Retry-After in whole seconds. HTTP dates and anything else are ignored.
  static Duration? parseRetryAfter(String? value) {
    if (value == null) return null;
    final seconds = int.tryParse(value.trim());
    if (seconds == null || seconds < 0) return null;
    return Duration(seconds: seconds);
  }

  static Map<Object?, Object?>? _errorObject(Object? body) {
    if (body is! Map) return null;
    final error = body['error'];
    return error is Map ? error : null;
  }

  static String? _errorCode(Object? body) {
    final code = _errorObject(body)?['code'];
    return code is String ? code : null;
  }

  static Set<String> _errorFields(Object? body) {
    final fields = _errorObject(body)?['fields'];
    if (fields is! List) return const <String>{};
    return fields.whereType<String>().toSet();
  }
}

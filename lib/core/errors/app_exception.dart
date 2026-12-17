/// Typed exceptions thrown by the API client and data sources.
///
/// Repositories turn them into an `AppFailure` with `ErrorMapper`; they never
/// reach a ViewModel. None of them carries raw server text, tokens or
/// personal data, so they are safe to log.
sealed class AppException implements Exception {
  const AppException();
}

/// No connection, DNS failure, connection reset.
final class NetworkException extends AppException {
  const NetworkException();
}

/// Connect, send or receive timeout.
final class RequestTimeoutException extends AppException {
  const RequestTimeoutException();
}

/// The server's certificate did not match a configured pin.
final class CertificatePinningException extends AppException {
  const CertificatePinningException();
}

/// HTTP 401, or the refresh token was rejected.
final class UnauthorizedException extends AppException {
  const UnauthorizedException();
}

/// HTTP 403 with error code `region_not_allowed`.
final class ForbiddenRegionException extends AppException {
  const ForbiddenRegionException();
}

/// HTTP 403 with error code `integrity_check_failed` (App Check or device).
final class IntegrityException extends AppException {
  const IntegrityException();
}

/// HTTP 429. [retryAfter] comes from the Retry-After header when present.
final class RateLimitedException extends AppException {
  const RateLimitedException({this.retryAfter});

  final Duration? retryAfter;
}

/// HTTP 400 or 422. [fields] holds the names the server rejected, never the
/// values.
final class ValidationException extends AppException {
  const ValidationException({this.fields = const <String>{}});

  final Set<String> fields;
}

/// HTTP 5xx, or another 4xx the app has no specific case for.
final class ServerException extends AppException {
  const ServerException({required this.statusCode});

  final int statusCode;
}

/// 404: the thing asked for does not exist, such as an unknown market.
final class NotFoundException extends AppException {
  const NotFoundException();
}

/// Why the server refused a practice trade (HTTP 409, Sprint 4 spec §3).
enum TradeRejection {
  insufficientBalance('insufficient_balance'),
  marketClosed('market_closed'),
  noLiquidity('no_liquidity');

  TradeRejection(this.code);

  /// The error code in the server's error body.
  final String code;

  /// Null for a code the app does not know.
  static TradeRejection? fromCode(String? code) {
    for (final rejection in values) {
      if (rejection.code == code) return rejection;
    }
    return null;
  }
}

/// HTTP 409 with a [TradeRejection] code.
final class TradeRejectedException extends AppException {
  const TradeRejectedException(this.reason);

  final TradeRejection reason;
}

/// Anything else, including an unreadable response body.
final class UnknownException extends AppException {
  const UnknownException();
}

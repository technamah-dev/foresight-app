/// A failure the UI may show. Carries a translation key, never raw server text.
sealed class AppFailure {
  const AppFailure({required this.messageKey});

  final String messageKey;
}

final class NetworkFailure extends AppFailure {
  const NetworkFailure({super.messageKey = 'failure.network'});
}

final class TimeoutFailure extends AppFailure {
  const TimeoutFailure({super.messageKey = 'failure.timeout'});
}

final class UnauthorizedFailure extends AppFailure {
  const UnauthorizedFailure({super.messageKey = 'failure.unauthorized'});
}

final class ForbiddenRegionFailure extends AppFailure {
  const ForbiddenRegionFailure({super.messageKey = 'failure.forbidden_region'});
}

final class RateLimitedFailure extends AppFailure {
  const RateLimitedFailure({super.messageKey = 'failure.rate_limited'});
}

final class ValidationFailure extends AppFailure {
  const ValidationFailure({super.messageKey = 'failure.validation'});
}

/// The thing asked for does not exist, such as an unknown market.
final class NotFoundFailure extends AppFailure {
  const NotFoundFailure({super.messageKey = 'failure.not_found'});
}

final class ServerFailure extends AppFailure {
  const ServerFailure({super.messageKey = 'failure.server'});
}

/// Compromised device, or App Check failed.
final class IntegrityFailure extends AppFailure {
  const IntegrityFailure({super.messageKey = 'failure.integrity'});
}

final class UnknownFailure extends AppFailure {
  const UnknownFailure({super.messageKey = 'failure.unknown'});
}

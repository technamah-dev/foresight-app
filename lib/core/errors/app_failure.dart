import 'package:foresight/core/errors/app_exception.dart';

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

/// The server refused a practice trade: not enough points, the market is
/// closed, or there is nothing to trade with.
final class TradeRejectedFailure extends AppFailure {
  const TradeRejectedFailure.insufficientBalance()
    : reason = TradeRejection.insufficientBalance,
      super(messageKey: 'failure.insufficient_balance');

  const TradeRejectedFailure.marketClosed()
    : reason = TradeRejection.marketClosed,
      super(messageKey: 'failure.market_closed');

  const TradeRejectedFailure.noLiquidity()
    : reason = TradeRejection.noLiquidity,
      super(messageKey: 'failure.no_liquidity');

  final TradeRejection reason;
}

/// The request needs Pro: the screen offers the paywall.
final class ProRequiredFailure extends AppFailure {
  const ProRequiredFailure({super.messageKey = 'failure.pro_required'});
}

/// The server refused an engagement request, with its own message each.
final class RefusedFailure extends AppFailure {
  RefusedFailure(this.refusal) : super(messageKey: 'failure.${refusal.code}');

  final Refusal refusal;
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

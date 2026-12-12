import 'package:foresight/core/errors/app_failure.dart';

/// One instance of every [AppFailure] case, with its default message key.
/// `test/core/errors/app_failure_test.dart` fails if a case is missing here.
const List<AppFailure> allAppFailures = <AppFailure>[
  NetworkFailure(),
  TimeoutFailure(),
  UnauthorizedFailure(),
  ForbiddenRegionFailure(),
  RateLimitedFailure(),
  ValidationFailure(),
  NotFoundFailure(),
  TradeRejectedFailure.insufficientBalance(),
  ServerFailure(),
  IntegrityFailure(),
  UnknownFailure(),
];

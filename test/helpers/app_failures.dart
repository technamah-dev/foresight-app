import 'package:foresight/core/errors/app_exception.dart';
import 'package:foresight/core/errors/app_failure.dart';

/// One instance of every [AppFailure] case, with its default message key.
/// `test/core/errors/app_failure_test.dart` fails if a case is missing here.
final List<AppFailure> allAppFailures = <AppFailure>[
  ..._constFailures,
  RefusedFailure(Refusal.alertExists),
];

const List<AppFailure> _constFailures = <AppFailure>[
  NetworkFailure(),
  TimeoutFailure(),
  UnauthorizedFailure(),
  ForbiddenRegionFailure(),
  RateLimitedFailure(),
  ValidationFailure(),
  NotFoundFailure(),
  TradeRejectedFailure.insufficientBalance(),
  ProRequiredFailure(),
  ServerFailure(),
  IntegrityFailure(),
  UnknownFailure(),
];

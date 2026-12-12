import 'package:foresight/core/errors/app_exception.dart';

/// One instance of every [AppException] case.
/// `test/core/errors/app_exception_test.dart` fails if a case is missing here.
const List<AppException> allAppExceptions = <AppException>[
  NetworkException(),
  RequestTimeoutException(),
  CertificatePinningException(),
  UnauthorizedException(),
  ForbiddenRegionException(),
  IntegrityException(),
  RateLimitedException(),
  ValidationException(),
  NotFoundException(),
  TradeRejectedException(TradeRejection.noLiquidity),
  ProRequiredException(),
  RefusedException(Refusal.ownCode),
  ServerException(statusCode: 500),
  UnknownException(),
];

import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/errors/app_exception.dart';

import '../../helpers/app_exceptions.dart';

// Exhaustive on purpose: adding a case stops this compiling until the case
// is added here and to `allAppExceptions`.
String _name(AppException exception) => switch (exception) {
  NetworkException() => 'network',
  RequestTimeoutException() => 'timeout',
  CertificatePinningException() => 'pinning',
  UnauthorizedException() => 'unauthorized',
  ForbiddenRegionException() => 'region',
  IntegrityException() => 'integrity',
  RateLimitedException() => 'rate limited',
  ValidationException() => 'validation',
  NotFoundException() => 'not found',
  TradeRejectedException() => 'trade rejected',
  ProRequiredException() => 'pro required',
  RefusedException() => 'refused',
  ServerException() => 'server',
  UnknownException() => 'unknown',
};

void main() {
  group('AppException', () {
    test('every case constructs and is an Exception', () {
      final names = allAppExceptions.map(_name).toSet();
      expect(names, hasLength(14));
      expect(allAppExceptions, everyElement(isA<Exception>()));
    });

    test('RateLimitedException carries an optional retryAfter', () {
      expect(const RateLimitedException().retryAfter, isNull);
      expect(
        const RateLimitedException(retryAfter: Duration(seconds: 7)).retryAfter,
        const Duration(seconds: 7),
      );
    });

    test('ValidationException carries field names, empty by default', () {
      expect(const ValidationException().fields, isEmpty);
      expect(
        const ValidationException(fields: <String>{'email'}).fields,
        <String>{'email'},
      );
    });

    test('TradeRejection reads only the codes it knows', () {
      for (final rejection in TradeRejection.values) {
        expect(TradeRejection.fromCode(rejection.code), rejection);
      }
      expect(TradeRejection.fromCode('other'), isNull);
      expect(TradeRejection.fromCode(null), isNull);
      expect(
        const TradeRejectedException(TradeRejection.marketClosed).reason,
        TradeRejection.marketClosed,
      );
    });

    test('ServerException carries the status code', () {
      expect(const ServerException(statusCode: 503).statusCode, 503);
    });

    test('no case prints server text', () {
      for (final exception in allAppExceptions) {
        expect(exception.toString(), startsWith('Instance of'));
      }
    });
  });
}

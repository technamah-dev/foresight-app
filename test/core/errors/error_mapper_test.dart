import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/errors/app_exception.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/errors/error_mapper.dart';
import 'package:foresight/core/utils/logger.dart';
import 'package:foresight/core/utils/result.dart';

import '../../helpers/app_exceptions.dart';
import '../../helpers/app_failures.dart';
import '../../helpers/recording_logger.dart';

final _options = RequestOptions(path: '/markets');

DioException _typed(DioExceptionType type, {Object? error}) =>
    DioException(requestOptions: _options, type: type, error: error);

DioException _status(
  int status, {
  Object? body,
  Map<String, List<String>> headers = const <String, List<String>>{},
}) => DioException(
  requestOptions: _options,
  type: DioExceptionType.badResponse,
  response: Response<Object?>(
    requestOptions: _options,
    statusCode: status,
    data: body,
    headers: Headers.fromMap(headers),
  ),
);

Map<String, Object?> _envelope(String code, [List<Object?>? fields]) =>
    <String, Object?>{
      'error': <String, Object?>{
        'code': code,
        'fields': ?fields,
        'message': 'server text that must never surface',
      },
    };

// Exhaustive on purpose, mirroring `test/helpers/app_failures.dart`.
Type _expectedFailure(AppException exception) => switch (exception) {
  NetworkException() => NetworkFailure,
  RequestTimeoutException() => TimeoutFailure,
  CertificatePinningException() => NetworkFailure,
  UnauthorizedException() => UnauthorizedFailure,
  ForbiddenRegionException() => ForbiddenRegionFailure,
  IntegrityException() => IntegrityFailure,
  RateLimitedException() => RateLimitedFailure,
  ValidationException() => ValidationFailure,
  NotFoundException() => NotFoundFailure,
  TradeRejectedException() => TradeRejectedFailure,
  ProRequiredException() => ProRequiredFailure,
  RefusedException() => RefusedFailure,
  ServerException() => ServerFailure,
  UnknownException() => UnknownFailure,
};

void main() {
  group('ErrorMapper.fromDio by type', () {
    final expectations = <DioExceptionType, Type>{
      DioExceptionType.connectionTimeout: RequestTimeoutException,
      DioExceptionType.sendTimeout: RequestTimeoutException,
      DioExceptionType.receiveTimeout: RequestTimeoutException,
      DioExceptionType.badCertificate: CertificatePinningException,
      DioExceptionType.connectionError: NetworkException,
      DioExceptionType.cancel: UnknownException,
      DioExceptionType.unknown: UnknownException,
      DioExceptionType.transformTimeout: UnknownException,
    };

    test('covers every DioExceptionType except badResponse', () {
      expect(
        expectations.keys.toSet(),
        DioExceptionType.values.toSet()..remove(DioExceptionType.badResponse),
      );
    });

    for (final MapEntry(key: type, value: expected) in expectations.entries) {
      test('$type → $expected', () {
        expect(ErrorMapper.fromDio(_typed(type)).runtimeType, expected);
      });
    }

    test('a typed AppException inside the error passes through', () {
      const inner = CertificatePinningException();
      expect(
        ErrorMapper.fromDio(_typed(DioExceptionType.unknown, error: inner)),
        same(inner),
      );
      const unauthorized = UnauthorizedException();
      expect(
        ErrorMapper.fromDio(_status(401).copyWith(error: unauthorized)),
        same(unauthorized),
      );
    });

    for (final error in <Object>[
      const SocketException('reset'),
      const HandshakeException('bad handshake'),
      const TlsException('tls'),
    ]) {
      test('unknown with ${error.runtimeType} → NetworkException', () {
        expect(
          ErrorMapper.fromDio(_typed(DioExceptionType.unknown, error: error)),
          isA<NetworkException>(),
        );
      });
    }

    test('unknown with any other error → UnknownException', () {
      expect(
        ErrorMapper.fromDio(
          _typed(DioExceptionType.unknown, error: const FormatException('x')),
        ),
        isA<UnknownException>(),
      );
    });
  });

  group('ErrorMapper.fromDio by status', () {
    test('400 and 422 → ValidationException with the field names only', () {
      final bad = ErrorMapper.fromDio(
        _status(400, body: _envelope('invalid', <Object?>['email', 3, null])),
      );
      expect(bad, isA<ValidationException>());
      expect((bad as ValidationException).fields, <String>{'email'});

      final unprocessable = ErrorMapper.fromDio(
        _status(422, body: _envelope('invalid', <Object?>['displayName'])),
      );
      expect((unprocessable as ValidationException).fields, <String>{
        'displayName',
      });
    });

    test('400 without an envelope → ValidationException with no fields', () {
      for (final body in <Object?>[
        null,
        'Bad Request',
        <String, Object?>{'error': 'text'},
        <String, Object?>{
          'error': <String, Object?>{'fields': 'email'},
        },
      ]) {
        final mapped = ErrorMapper.fromDio(_status(400, body: body));
        expect((mapped as ValidationException).fields, isEmpty);
      }
    });

    test('401 → UnauthorizedException', () {
      expect(ErrorMapper.fromDio(_status(401)), isA<UnauthorizedException>());
    });

    test('403 region_not_allowed → ForbiddenRegionException', () {
      expect(
        ErrorMapper.fromDio(
          _status(403, body: _envelope(ErrorMapper.regionNotAllowedCode)),
        ),
        isA<ForbiddenRegionException>(),
      );
    });

    test('403 integrity_check_failed → IntegrityException', () {
      expect(
        ErrorMapper.fromDio(
          _status(403, body: _envelope(ErrorMapper.integrityCheckFailedCode)),
        ),
        isA<IntegrityException>(),
      );
    });

    test('403 with another code or no body → ServerException(403)', () {
      for (final body in <Object?>[_envelope('forbidden'), null, 'Forbidden']) {
        final mapped = ErrorMapper.fromDio(_status(403, body: body));
        expect(mapped, isA<ServerException>());
        expect((mapped as ServerException).statusCode, 403);
      }
    });

    test('404 → NotFoundException', () {
      expect(ErrorMapper.fromDio(_status(404)), isA<NotFoundException>());
      expect(
        ErrorMapper.toFailure(const NotFoundException()),
        isA<NotFoundFailure>(),
      );
    });

    test('409 with a trade code → TradeRejectedException', () {
      for (final rejection in TradeRejection.values) {
        final mapped = ErrorMapper.fromDio(
          _status(409, body: _envelope(rejection.code)),
        );
        expect(
          mapped,
          isA<TradeRejectedException>().having(
            (e) => e.reason,
            'reason',
            rejection,
          ),
        );
        final failure = ErrorMapper.toFailure(mapped);
        expect(
          failure,
          isA<TradeRejectedFailure>().having(
            (f) => f.reason,
            'reason',
            rejection,
          ),
        );
        expect(failure.messageKey, 'failure.${rejection.code}');
      }
    });

    test('403 pro_required → ProRequiredException', () {
      final mapped = ErrorMapper.fromDio(
        _status(403, body: _envelope('pro_required')),
      );

      expect(mapped, isA<ProRequiredException>());
      expect(ErrorMapper.toFailure(mapped), isA<ProRequiredFailure>());
    });

    test('a refusal code on 409 or 400 → RefusedException', () {
      for (final refusal in Refusal.values) {
        for (final status in <int>[409, 400]) {
          final mapped = ErrorMapper.fromDio(
            _status(status, body: _envelope(refusal.code)),
          );
          expect(
            mapped,
            isA<RefusedException>().having(
              (e) => e.refusal,
              'refusal',
              refusal,
            ),
            reason: '$status ${refusal.code}',
          );
          final failure = ErrorMapper.toFailure(mapped);
          expect(failure.messageKey, 'failure.${refusal.code}');
        }
      }
    });

    test('400 with another code is still a validation error', () {
      expect(
        ErrorMapper.fromDio(_status(400, body: _envelope('invalid_alert'))),
        isA<ValidationException>(),
      );
    });

    test('409 with another code or none → UnknownException', () {
      for (final body in <Object?>[null, _envelope('other'), 'text']) {
        expect(
          ErrorMapper.fromDio(_status(409, body: body)),
          isA<UnknownException>(),
        );
      }
    });

    test('other unhandled 4xx → UnknownException', () {
      for (final status in <int>[405, 409, 410, 418]) {
        expect(
          ErrorMapper.fromDio(_status(status)),
          isA<UnknownException>(),
          reason: '$status',
        );
      }
    });

    test('429 with Retry-After seconds → RateLimitedException', () {
      final mapped = ErrorMapper.fromDio(
        _status(
          429,
          headers: <String, List<String>>{
            'retry-after': <String>['12'],
          },
        ),
      );
      expect(
        (mapped as RateLimitedException).retryAfter,
        const Duration(seconds: 12),
      );
    });

    test('429 without or with an unreadable Retry-After → null', () {
      for (final headers in <Map<String, List<String>>>[
        const <String, List<String>>{},
        <String, List<String>>{
          'retry-after': <String>['Wed, 21 Oct 2026 07:28:00 GMT'],
        },
        <String, List<String>>{
          'retry-after': <String>['-5'],
        },
        <String, List<String>>{
          'retry-after': <String>['soon'],
        },
      ]) {
        final mapped = ErrorMapper.fromDio(_status(429, headers: headers));
        expect((mapped as RateLimitedException).retryAfter, isNull);
      }
    });

    for (final status in <int>[500, 502, 503, 599]) {
      test('$status → ServerException($status)', () {
        final mapped = ErrorMapper.fromDio(_status(status));
        expect((mapped as ServerException).statusCode, status);
      });
    }

    test('badResponse without a response → UnknownException', () {
      expect(
        ErrorMapper.fromDio(_typed(DioExceptionType.badResponse)),
        isA<UnknownException>(),
      );
    });
  });

  group('ErrorMapper.parseRetryAfter', () {
    test('reads whole seconds and ignores the rest', () {
      expect(ErrorMapper.parseRetryAfter(' 3 '), const Duration(seconds: 3));
      expect(ErrorMapper.parseRetryAfter('0'), Duration.zero);
      expect(ErrorMapper.parseRetryAfter(null), isNull);
      expect(ErrorMapper.parseRetryAfter('1.5'), isNull);
    });
  });

  group('ErrorMapper.toFailure', () {
    for (final exception in allAppExceptions) {
      test('${exception.runtimeType} → ${_expectedFailure(exception)}', () {
        expect(
          ErrorMapper.toFailure(exception).runtimeType,
          _expectedFailure(exception),
        );
      });
    }

    test('every AppFailure case is reachable from some AppException', () {
      final reached = allAppExceptions
          .map((e) => ErrorMapper.toFailure(e).runtimeType)
          .toSet();
      expect(reached, allAppFailures.map((f) => f.runtimeType).toSet());
    });

    test('a pinning failure never claims the device is compromised', () {
      expect(
        ErrorMapper.toFailure(const CertificatePinningException()),
        isNot(isA<IntegrityFailure>()),
      );
    });

    test('anything that is not an AppException → UnknownFailure', () {
      expect(ErrorMapper.toFailure(StateError('x')), isA<UnknownFailure>());
      expect(ErrorMapper.toFailure('text'), isA<UnknownFailure>());
    });
  });

  group('ErrorMapper.guard', () {
    test('returns Ok with the value', () async {
      final result = await ErrorMapper.guard(() async => 42);
      expect(result, isA<Ok<int>>());
      expect((result as Ok<int>).value, 42);
    });

    test('maps an AppException without logging', () async {
      final logger = RecordingLogger();
      final result = await ErrorMapper.guard<int>(
        () async => throw const ForbiddenRegionException(),
        logger: logger,
      );
      expect((result as Err<int>).failure, isA<ForbiddenRegionFailure>());
      expect(logger.records, isEmpty);
    });

    test(
      'maps anything else to UnknownFailure and logs only its type',
      () async {
        final logger = RecordingLogger();
        final result = await ErrorMapper.guard<int>(
          () async => throw StateError('user sample.trader@example.com'),
          logger: logger,
        );
        expect((result as Err<int>).failure, isA<UnknownFailure>());
        expect(logger.messagesAt(LogLevel.warning), <String>[
          'unexpected error: StateError',
        ]);
        expect(logger.lines.join(), isNot(contains('example.com')));
      },
    );
  });
}

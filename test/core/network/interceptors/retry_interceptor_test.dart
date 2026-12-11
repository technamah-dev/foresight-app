import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/errors/app_exception.dart';
import 'package:foresight/core/network/api_client.dart';
import 'package:foresight/core/network/dio_factory.dart';
import 'package:foresight/core/network/interceptors/retry_interceptor.dart';

import '../../../helpers/fake_http_adapter.dart';

/// Returns the given values in turn, then the last one forever.
final class _ScriptedRandom implements Random {
  _ScriptedRandom(this._values);

  final List<double> _values;
  int _index = 0;

  @override
  double nextDouble() =>
      _values[_index < _values.length ? _index++ : _values.length - 1];

  @override
  int nextInt(int max) => (nextDouble() * max).floor();

  @override
  bool nextBool() => nextDouble() >= 0.5;
}

void main() {
  late FakeHttpAdapter adapter;
  late List<Duration> delays;
  late DioApiClient client;
  late Dio dio;

  void build({Random? random}) {
    dio = Dio(BaseOptions(baseUrl: 'https://api.test.invalid/v1'))
      ..httpClientAdapter = adapter;
    dio.interceptors.add(
      RetryInterceptor(
        dio: dio,
        delay: (duration) async => delays.add(duration),
        random: random ?? _ScriptedRandom(<double>[1]),
      ),
    );
    client = DioApiClient(dio);
  }

  setUp(() {
    adapter = FakeHttpAdapter();
    delays = <Duration>[];
    build();
  });

  group('retries a GET', () {
    for (final status in <int>[429, 500, 502, 503, 504]) {
      test('on $status, three times, then fails', () async {
        adapter.handler = (_) => FakeHttpAdapter.json(status, null);

        await expectLater(client.get('/markets'), throwsA(isA<AppException>()));
        expect(adapter.requests, hasLength(4));
        expect(delays, hasLength(3));
      });
    }

    for (final type in <DioExceptionType>[
      DioExceptionType.connectionError,
      DioExceptionType.connectionTimeout,
      DioExceptionType.receiveTimeout,
    ]) {
      test('on $type, three times, then fails', () async {
        adapter.handler = (options) => FakeHttpAdapter.fail(options, type);

        await expectLater(client.get('/markets'), throwsA(isA<AppException>()));
        expect(adapter.requests, hasLength(4));
      });
    }

    test('and returns the first success', () async {
      adapter = FakeHttpAdapter.sequence(<AdapterHandler>[
        (_) => FakeHttpAdapter.json(503, null),
        (_) => FakeHttpAdapter.json(200, <String, Object?>{'ok': true}),
      ]);
      build();

      expect(await client.get('/markets'), <String, Object?>{'ok': true});
      expect(adapter.requests, hasLength(2));
      expect(adapter.requests.last.extra[ApiExtras.retryAttempt], 1);
    });

    test('counting attempts in extra[retryAttempt]', () async {
      adapter.handler = (_) => FakeHttpAdapter.json(503, null);

      await expectLater(client.get('/markets'), throwsA(isA<AppException>()));
      expect(
        adapter.requests.map((r) => r.extra[ApiExtras.retryAttempt]),
        <Object?>[null, 1, 2, 3],
      );
    });
  });

  group('backoff', () {
    test(
      'full jitter from the injected Random, doubling per attempt',
      () async {
        build(random: _ScriptedRandom(<double>[1, 0.5, 0.25]));
        adapter.handler = (_) => FakeHttpAdapter.json(503, null);

        await expectLater(client.get('/markets'), throwsA(isA<AppException>()));
        expect(delays, const <Duration>[
          Duration(milliseconds: 500),
          Duration(milliseconds: 500),
          Duration(milliseconds: 500),
        ]);
      },
    );

    test('Retry-After is honoured', () async {
      adapter.handler = (_) => FakeHttpAdapter.json(
        429,
        null,
        headers: <String, List<String>>{
          'retry-after': <String>['2'],
        },
      );

      await expectLater(client.get('/markets'), throwsA(isA<AppException>()));
      expect(delays, everyElement(const Duration(seconds: 2)));
    });

    test('Retry-After is capped at the policy maximum', () async {
      adapter.handler = (_) => FakeHttpAdapter.json(
        429,
        null,
        headers: <String, List<String>>{
          'retry-after': <String>['3600'],
        },
      );

      await expectLater(client.get('/markets'), throwsA(isA<AppException>()));
      expect(delays, everyElement(const RetryPolicy().maxDelay));
    });
  });

  group('safe to repeat', () {
    test('PUT, DELETE, HEAD and OPTIONS are retried', () async {
      adapter.handler = (_) => FakeHttpAdapter.json(503, null);

      for (final method in <String>['PUT', 'DELETE', 'HEAD', 'OPTIONS']) {
        adapter.requests.clear();
        await expectLater(
          dio.request<Object?>('/x', options: Options(method: method)),
          throwsA(isA<DioException>()),
        );
        expect(adapter.requests, hasLength(4), reason: method);
      }
    });

    test('a POST without an Idempotency-Key is never retried', () async {
      adapter.handler = (_) => FakeHttpAdapter.json(503, null);

      await expectLater(
        client.post('/practice/orders'),
        throwsA(isA<ServerException>()),
      );
      expect(adapter.requests, hasLength(1));
      expect(delays, isEmpty);
    });

    test('a PATCH without an Idempotency-Key is never retried', () async {
      adapter.handler = (options) =>
          FakeHttpAdapter.fail(options, DioExceptionType.connectionError);

      await expectLater(client.patch('/me'), throwsA(isA<NetworkException>()));
      expect(adapter.requests, hasLength(1));
    });

    test('a POST with an Idempotency-Key is retried', () async {
      adapter = FakeHttpAdapter.sequence(<AdapterHandler>[
        (options) =>
            FakeHttpAdapter.fail(options, DioExceptionType.receiveTimeout),
        (_) => FakeHttpAdapter.json(201, <String, Object?>{'orderId': 'x'}),
      ]);
      build();

      final body = await client.post(
        '/practice/orders',
        idempotencyKey: '5e7f1f07-6d2b-4c4b-9a3e-2b8f1f1e2d3c',
      );

      expect(body, <String, Object?>{'orderId': 'x'});
      expect(adapter.requests, hasLength(2));
      expect(
        adapter.requests.map((r) => r.headers[ApiHeaders.idempotencyKey]),
        everyElement('5e7f1f07-6d2b-4c4b-9a3e-2b8f1f1e2d3c'),
      );
    });
  });

  group('never retried', () {
    for (final status in <int>[400, 401, 403, 404, 409, 422]) {
      test('status $status', () async {
        adapter.handler = (_) => FakeHttpAdapter.json(status, null);

        await expectLater(client.get('/markets'), throwsA(isA<AppException>()));
        expect(adapter.requests, hasLength(1));
      });
    }

    test('a send timeout (the request may have arrived)', () async {
      adapter.handler = (options) =>
          FakeHttpAdapter.fail(options, DioExceptionType.sendTimeout);

      await expectLater(client.get('/markets'), throwsA(isA<AppException>()));
      expect(adapter.requests, hasLength(1));
    });

    test('a certificate pinning failure', () async {
      adapter.handler = (options) => throw DioException(
        requestOptions: options,
        error: const CertificatePinningException(),
      );

      await expectLater(
        client.get('/markets'),
        throwsA(isA<CertificatePinningException>()),
      );
      expect(adapter.requests, hasLength(1));
    });

    test('a cancelled request', () async {
      adapter.handler = (options) =>
          FakeHttpAdapter.fail(options, DioExceptionType.cancel);

      await expectLater(client.get('/markets'), throwsA(isA<AppException>()));
      expect(adapter.requests, hasLength(1));
    });
  });
}

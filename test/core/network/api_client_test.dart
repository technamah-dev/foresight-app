import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/errors/app_exception.dart';
import 'package:foresight/core/network/api_client.dart';
import 'package:foresight/core/network/connection_monitor.dart';

import '../../helpers/fake_http_adapter.dart';

void main() {
  late FakeHttpAdapter adapter;
  late DioApiClient client;

  setUp(() {
    adapter = FakeHttpAdapter();
    final dio = Dio(BaseOptions(baseUrl: 'https://api.test.invalid/v1'))
      ..httpClientAdapter = adapter;
    client = DioApiClient(dio);
  });

  RequestOptions lastRequest() => adapter.requests.single;

  group('verbs', () {
    test('get sends GET to the base URL plus the path', () async {
      adapter.handler = (_) =>
          FakeHttpAdapter.json(200, <String, Object?>{'markets': <Object?>[]});

      final body = await client.get('/markets');

      expect(body, <String, Object?>{'markets': <Object?>[]});
      expect(lastRequest().method, 'GET');
      expect(
        lastRequest().uri.toString(),
        'https://api.test.invalid/v1/markets',
      );
    });

    test('get drops null query values and keeps the rest', () async {
      await client.get(
        '/markets',
        query: <String, Object?>{
          'category': 'economy',
          'cursor': null,
          'limit': 20,
        },
      );

      expect(lastRequest().queryParameters, <String, Object?>{
        'category': 'economy',
        'limit': 20,
      });
      expect(lastRequest().uri.query, 'category=economy&limit=20');
    });

    test('post sends the JSON body and the Idempotency-Key', () async {
      adapter.handler = (_) => FakeHttpAdapter.json(201, <String, Object?>{
        'orderId': 'ord_sample_1',
      });

      final body = await client.post(
        '/practice/orders',
        body: <String, Object?>{'ticker': 'SAMPLE-CPI-27JAN', 'contracts': 1},
        idempotencyKey: 'c7b6b0b4-55d8-4d4e-9a65-0e3c51a8a7e4',
      );

      expect(body, <String, Object?>{'orderId': 'ord_sample_1'});
      final request = lastRequest();
      expect(request.method, 'POST');
      expect(request.data, <String, Object?>{
        'ticker': 'SAMPLE-CPI-27JAN',
        'contracts': 1,
      });
      expect(
        request.headers[ApiHeaders.idempotencyKey],
        'c7b6b0b4-55d8-4d4e-9a65-0e3c51a8a7e4',
      );
      expect(request.contentType, startsWith(Headers.jsonContentType));
    });

    test('post without a key sends no Idempotency-Key', () async {
      await client.post('/auth/otp/request', body: <String, Object?>{});

      expect(
        lastRequest().headers.containsKey(ApiHeaders.idempotencyKey),
        isFalse,
      );
    });

    test('put, patch and delete use their verbs and send the body', () async {
      await client.put('/me', body: <String, Object?>{'a': 1});
      await client.patch('/me', body: <String, Object?>{'b': 2});
      await client.delete('/me', body: <String, Object?>{'c': 3});

      expect(
        adapter.requests.map((r) => <Object?>[r.method, r.path, r.data]),
        <Object?>[
          <Object?>[
            'PUT',
            '/me',
            <String, Object?>{'a': 1},
          ],
          <Object?>[
            'PATCH',
            '/me',
            <String, Object?>{'b': 2},
          ],
          <Object?>[
            'DELETE',
            '/me',
            <String, Object?>{'c': 3},
          ],
        ],
      );
    });

    test('a list body is returned as a list', () async {
      adapter.handler = (_) => FakeHttpAdapter.json(200, <Object?>[1, 2]);

      expect(await client.get('/alerts'), <Object?>[1, 2]);
    });
  });

  group('authentication flag', () {
    test('authenticated requests carry no skipAuth extra', () async {
      await client.get('/me');

      expect(lastRequest().extra.containsKey(ApiExtras.skipAuth), isFalse);
    });

    test('authenticated: false sets extra[skipAuth] on every verb', () async {
      await client.get('/config', authenticated: false);
      await client.post('/auth/refresh', authenticated: false);
      await client.put('/x', authenticated: false);
      await client.patch('/x', authenticated: false);
      await client.delete('/x', authenticated: false);

      expect(
        adapter.requests.map((r) => r.extra[ApiExtras.skipAuth]),
        everyElement(isTrue),
      );
    });
  });

  group('response bodies', () {
    test('an empty body and a 204 return null', () async {
      adapter.handler = (_) => FakeHttpAdapter.empty(204);
      expect(await client.post('/auth/logout'), isNull);

      adapter.handler = (_) => FakeHttpAdapter.empty(200);
      expect(await client.get('/me'), isNull);

      adapter.handler = (_) => FakeHttpAdapter.text(200, '');
      expect(await client.get('/me'), isNull);
    });

    test('a non-JSON body throws UnknownException', () async {
      adapter.handler = (_) =>
          FakeHttpAdapter.text(200, '<html>Sign in to the Wi-Fi</html>');

      await expectLater(client.get('/me'), throwsA(isA<UnknownException>()));
    });

    test('a JSON scalar throws UnknownException', () async {
      adapter.handler = (_) => FakeHttpAdapter.json(200, 42);

      await expectLater(client.get('/me'), throwsA(isA<UnknownException>()));
    });

    test('malformed JSON throws UnknownException', () async {
      adapter.handler = (_) => FakeHttpAdapter.text(
        200,
        '{"markets": [',
        contentType: Headers.jsonContentType,
      );

      await expectLater(client.get('/me'), throwsA(isA<UnknownException>()));
    });
  });

  group('errors', () {
    test('an error status is mapped to its AppException', () async {
      adapter.handler = (_) => FakeHttpAdapter.json(403, <String, Object?>{
        'error': <String, Object?>{'code': 'region_not_allowed'},
      });

      await expectLater(
        client.post('/eligibility/check'),
        throwsA(isA<ForbiddenRegionException>()),
      );
    });

    test('a 401 is mapped to UnauthorizedException', () async {
      adapter.handler = (_) => FakeHttpAdapter.json(401, null);

      await expectLater(
        client.get('/me'),
        throwsA(isA<UnauthorizedException>()),
      );
    });

    test('a transport failure is mapped to NetworkException', () async {
      adapter.handler = (options) =>
          FakeHttpAdapter.fail(options, DioExceptionType.connectionError);

      await expectLater(client.get('/me'), throwsA(isA<NetworkException>()));
    });

    test('a timeout is mapped to RequestTimeoutException', () async {
      adapter.handler = (options) =>
          FakeHttpAdapter.fail(options, DioExceptionType.receiveTimeout);

      await expectLater(
        client.delete('/me'),
        throwsA(isA<RequestTimeoutException>()),
      );
    });
  });

  group('connection status (Sprint 18)', () {
    late ConnectionMonitor monitor;

    setUp(() {
      monitor = ConnectionMonitor();
      addTearDown(monitor.close);
      final dio = Dio(BaseOptions(baseUrl: 'https://api.test.invalid/v1'))
        ..httpClientAdapter = adapter;
      client = DioApiClient(dio, connection: monitor);
    });

    Future<void> failWith(DioExceptionType type) async {
      adapter.handler = (options) => FakeHttpAdapter.fail(options, type);
      await expectLater(client.get('/me'), throwsA(isA<AppException>()));
    }

    test('a transport failure is offline; an answer is online', () async {
      await failWith(DioExceptionType.connectionError);
      expect(monitor.offline, isTrue);

      adapter.handler = (_) => FakeHttpAdapter.json(200, <String, Object?>{});
      await client.get('/me');
      expect(monitor.offline, isFalse);
    });

    test('an error status still means the server answered', () async {
      await failWith(DioExceptionType.connectionError);
      adapter.handler = (_) => FakeHttpAdapter.json(503, null);
      await expectLater(client.get('/me'), throwsA(isA<AppException>()));

      expect(monitor.offline, isFalse);
    });

    test('timeouts and cancellations change nothing', () async {
      await failWith(DioExceptionType.receiveTimeout);
      await failWith(DioExceptionType.cancel);
      expect(monitor.offline, isFalse);

      await failWith(DioExceptionType.connectionError);
      await failWith(DioExceptionType.connectionTimeout);
      expect(monitor.offline, isTrue);
    });
  });
}

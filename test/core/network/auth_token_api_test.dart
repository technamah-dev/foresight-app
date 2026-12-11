import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/errors/app_exception.dart';
import 'package:foresight/core/network/api_client.dart';
import 'package:foresight/core/network/auth_token_api.dart';

import '../../helpers/fake_http_adapter.dart';

void main() {
  final receivedAt = DateTime.utc(2026, 12, 11, 9);
  late FakeHttpAdapter adapter;
  late DioAuthTokenApi api;

  setUp(() {
    adapter = FakeHttpAdapter();
    final dio = Dio(BaseOptions(baseUrl: 'https://api.test.invalid/v1'))
      ..httpClientAdapter = adapter;
    api = DioAuthTokenApi(dio, now: () => receivedAt);
  });

  group('refresh', () {
    test('posts the refresh token to /auth/refresh without auth', () async {
      adapter.handler = (_) => FakeHttpAdapter.json(200, <String, Object?>{
        'accessToken': 'access-2',
        'refreshToken': 'refresh-2',
        'expiresIn': 900,
      });

      final tokens = await api.refresh('refresh-1');

      final request = adapter.requests.single;
      expect(request.method, 'POST');
      expect(request.path, '/auth/refresh');
      expect(request.data, <String, Object?>{'refreshToken': 'refresh-1'});
      expect(request.extra[ApiExtras.skipAuth], isTrue);
      expect(request.headers.containsKey(ApiHeaders.authorization), isFalse);
      expect(tokens.accessToken, 'access-2');
      expect(tokens.refreshToken, 'refresh-2');
      expect(
        tokens.accessTokenExpiresAt,
        receivedAt.add(const Duration(seconds: 900)),
      );
    });

    test('a malformed response throws UnknownException', () async {
      for (final body in <Object?>[
        <String, Object?>{'accessToken': 'a', 'refreshToken': 'r'},
        <String, Object?>{
          'accessToken': 'a',
          'refreshToken': 'r',
          'expiresIn': '900',
        },
        <String, Object?>{
          'accessToken': '',
          'refreshToken': 'r',
          'expiresIn': 9,
        },
        <Object?>['a', 'r', 900],
        null,
      ]) {
        adapter.handler = (_) => FakeHttpAdapter.json(200, body);

        await expectLater(
          api.refresh('refresh-1'),
          throwsA(isA<UnknownException>()),
          reason: '$body',
        );
      }
    });

    test('a rejected refresh token throws UnauthorizedException', () async {
      adapter.handler = (_) => FakeHttpAdapter.json(401, null);

      await expectLater(
        api.refresh('refresh-1'),
        throwsA(isA<UnauthorizedException>()),
      );
    });

    test('a transport failure throws its mapped exception', () async {
      adapter.handler = (options) =>
          FakeHttpAdapter.fail(options, DioExceptionType.connectionError);

      await expectLater(
        api.refresh('refresh-1'),
        throwsA(isA<NetworkException>()),
      );
    });
  });

  group('logout', () {
    test('posts to /auth/logout without auth', () async {
      adapter.handler = (_) => FakeHttpAdapter.empty(204);

      await api.logout(refreshToken: 'refresh-1', allDevices: false);

      final request = adapter.requests.single;
      expect(request.method, 'POST');
      expect(request.path, '/auth/logout');
      expect(request.data, <String, Object?>{'refreshToken': 'refresh-1'});
      expect(request.extra[ApiExtras.skipAuth], isTrue);
    });

    test('posts to /auth/logout-all for every device', () async {
      adapter.handler = (_) => FakeHttpAdapter.empty(204);

      await api.logout(refreshToken: 'refresh-1', allDevices: true);

      expect(adapter.requests.single.path, '/auth/logout-all');
    });

    test('a failure throws its mapped exception', () async {
      adapter.handler = (_) => FakeHttpAdapter.json(500, null);

      await expectLater(
        api.logout(refreshToken: 'refresh-1', allDevices: false),
        throwsA(isA<ServerException>()),
      );
    });
  });
}

import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/errors/app_exception.dart';
import 'package:foresight/core/network/api_client.dart';
import 'package:foresight/core/network/interceptors/auth_interceptor.dart';
import 'package:foresight/core/security/secure_storage_service.dart';
import 'package:foresight/core/services/secure_session_service.dart';
import 'package:foresight/core/services/session_service.dart';

import '../../../helpers/fake_http_adapter.dart';
import '../../../helpers/fake_secure_storage_service.dart';
import '../../../helpers/fake_session_manager.dart';

/// Answers 200 to `Bearer <valid>`, 401 to anything else.
AdapterHandler _acceptOnly(String valid) => (options) {
  final auth = options.headers[ApiHeaders.authorization];
  return auth == 'Bearer $valid'
      ? FakeHttpAdapter.json(200, <String, Object?>{'ok': true})
      : FakeHttpAdapter.json(401, null);
};

/// Token endpoint whose refresh waits for [gate].
final class _GatedTokenApi implements AuthTokenApi {
  final Completer<void> gate = Completer<void>();
  int refreshCalls = 0;

  @override
  Future<AuthTokens> refresh(String refreshToken) async {
    refreshCalls++;
    await gate.future;
    return AuthTokens(
      accessToken: 'new-access',
      refreshToken: 'refresh-2',
      accessTokenExpiresAt: DateTime.utc(2030),
    );
  }

  @override
  Future<void> logout({
    required String refreshToken,
    required bool allDevices,
  }) async {}
}

/// Reports a successful refresh, but the session ended meanwhile.
final class _SignsOutWhileRefreshing extends FakeSessionManager {
  _SignsOutWhileRefreshing()
    : super(isAuthenticated: true, accessToken: 'access-1');

  @override
  Future<bool> refreshTokens() async {
    refreshCalls++;
    accessToken = null;
    return true;
  }
}

void main() {
  late FakeHttpAdapter adapter;

  ({Dio dio, ApiClient client}) build(TokenProvider tokens) {
    final dio = Dio(BaseOptions(baseUrl: 'https://api.test.invalid/v1'))
      ..httpClientAdapter = adapter;
    dio.interceptors.add(AuthInterceptor(tokens: tokens, dio: dio));
    return (dio: dio, client: DioApiClient(dio));
  }

  String? authOf(RequestOptions options) =>
      options.headers[ApiHeaders.authorization] as String?;

  setUp(() => adapter = FakeHttpAdapter());

  group('before sending', () {
    for (final status in [200, 401]) {
      test(
        'discards a late $status from another session without replay',
        () async {
          final session = FakeSessionManager(
            isAuthenticated: true,
            accessToken: 'first',
          );
          adapter.handler = (_) async {
            await session.signOut();
            session.accessToken = 'second';
            return FakeHttpAdapter.json(status, null);
          };
          await expectLater(
            build(session).client.delete('/me'),
            throwsA(isA<UnauthorizedException>()),
          );
          expect(adapter.requests, hasLength(1));
          expect(session.refreshCalls, 0);
        },
      );
    }

    for (final (status, code) in [
      (401, 'app_check_failed'),
      (403, 'integrity_check_failed'),
    ]) {
      test('device rejection $status does not rotate tokens', () async {
        final session = FakeSessionManager(
          isAuthenticated: true,
          accessToken: 'access',
        );
        adapter.handler = (_) async => FakeHttpAdapter.json(status, {
          'error': {'code': code},
        });
        await expectLater(
          build(session).client.get('/me'),
          throwsA(isA<IntegrityException>()),
        );
        expect(session.refreshCalls, 0);
      });
    }

    test('attaches the access token as a Bearer header', () async {
      final session = FakeSessionManager(
        isAuthenticated: true,
        accessToken: 'access-1',
      );

      await build(session).client.get('/me');

      expect(authOf(adapter.requests.single), 'Bearer access-1');
      expect(session.refreshCalls, 0);
    });

    test('sends no header when signed out', () async {
      await build(FakeSessionManager()).client.get('/markets');

      expect(
        adapter.requests.single.headers.containsKey(ApiHeaders.authorization),
        isFalse,
      );
    });

    test('leaves a skipAuth request untouched', () async {
      final session = FakeSessionManager(
        isAuthenticated: true,
        accessToken: 'access-1',
        expiresSoon: true,
      );

      await build(session).client.post('/auth/refresh', authenticated: false);

      expect(
        adapter.requests.single.headers.containsKey(ApiHeaders.authorization),
        isFalse,
      );
      expect(session.refreshCalls, 0);
    });

    test('refreshes a token that is about to expire first', () async {
      final session = FakeSessionManager(
        isAuthenticated: true,
        accessToken: 'access-1',
        expiresSoon: true,
        refreshedAccessToken: 'access-2',
      );

      await build(session).client.get('/me');

      expect(session.refreshCalls, 1);
      expect(authOf(adapter.requests.single), 'Bearer access-2');
    });
  });

  group('on 401', () {
    test('refreshes once, retries once and succeeds', () async {
      adapter.handler = _acceptOnly('access-2');
      final session = FakeSessionManager(
        isAuthenticated: true,
        accessToken: 'access-1',
        refreshedAccessToken: 'access-2',
      );

      final body = await build(session).client.get('/me');

      expect(body, <String, Object?>{'ok': true});
      expect(session.refreshCalls, 1);
      expect(adapter.requests.map(authOf), <String>[
        'Bearer access-1',
        'Bearer access-2',
      ]);
      expect(adapter.requests.last.extra[ApiExtras.authRetried], isTrue);
    });

    test('a second 401 on the retry ends with UnauthorizedException, '
        'without looping', () async {
      adapter.handler = (_) => FakeHttpAdapter.json(401, null);
      final session = FakeSessionManager(
        isAuthenticated: true,
        accessToken: 'access-1',
      );

      await expectLater(
        build(session).client.get('/me'),
        throwsA(isA<UnauthorizedException>()),
      );
      expect(session.refreshCalls, 1);
      expect(adapter.requests, hasLength(2));
    });

    test(
      'a failed refresh ends with UnauthorizedException and no retry',
      () async {
        adapter.handler = (_) => FakeHttpAdapter.json(401, null);
        final session = FakeSessionManager(
          isAuthenticated: true,
          accessToken: 'access-1',
          refreshResult: false,
        );

        await expectLater(
          build(session).client.get('/me'),
          throwsA(isA<UnauthorizedException>()),
        );
        expect(session.refreshCalls, 1);
        expect(adapter.requests, hasLength(1));
      },
    );

    test(
      'a token refreshed meanwhile is retried without a new refresh',
      () async {
        final session = FakeSessionManager(
          isAuthenticated: true,
          accessToken: 'access-1',
        );
        adapter.handler = (options) {
          if (authOf(options) == 'Bearer access-1') {
            // Another request refreshed while this one was on the wire.
            session.accessToken = 'access-2';
            return FakeHttpAdapter.json(401, null);
          }
          return FakeHttpAdapter.json(200, <String, Object?>{'ok': true});
        };

        expect(await build(session).client.get('/me'), isNotNull);
        expect(session.refreshCalls, 0);
        expect(adapter.requests.map(authOf), <String>[
          'Bearer access-1',
          'Bearer access-2',
        ]);
      },
    );

    test(
      'a refresh that leaves no token ends with UnauthorizedException',
      () async {
        adapter.handler = (_) => FakeHttpAdapter.json(401, null);
        final session = _SignsOutWhileRefreshing();

        await expectLater(
          build(session).client.get('/me'),
          throwsA(isA<UnauthorizedException>()),
        );
        expect(adapter.requests, hasLength(1));
      },
    );

    test('a 401 without an Authorization header is passed on', () async {
      adapter.handler = (_) => FakeHttpAdapter.json(401, null);
      final session = FakeSessionManager();

      await expectLater(
        build(session).client.get('/me'),
        throwsA(isA<UnauthorizedException>()),
      );
      expect(session.refreshCalls, 0);
      expect(adapter.requests, hasLength(1));
    });

    test('a 401 on a skipAuth request is passed on', () async {
      adapter.handler = (_) => FakeHttpAdapter.json(401, null);
      final session = FakeSessionManager(
        isAuthenticated: true,
        accessToken: 'access-1',
      );

      await expectLater(
        build(session).client.post('/auth/refresh', authenticated: false),
        throwsA(isA<UnauthorizedException>()),
      );
      expect(session.refreshCalls, 0);
    });

    test('other errors are passed on untouched', () async {
      adapter.handler = (_) => FakeHttpAdapter.json(503, null);
      final session = FakeSessionManager(
        isAuthenticated: true,
        accessToken: 'access-1',
      );

      await expectLater(
        build(session).client.get('/me'),
        throwsA(isA<ServerException>()),
      );
      expect(session.refreshCalls, 0);
    });

    test('three concurrent 401s share one refresh and all three retries '
        'succeed (real SecureSessionService)', () async {
      final storage = FakeSecureStorageService(<SecureKey, String>{
        SecureKey.accessToken: 'old-access',
        SecureKey.refreshToken: 'refresh-1',
        SecureKey.accessTokenExpiresAt: '2030-01-01T00:00:00.000Z',
      });
      final tokenApi = _GatedTokenApi();
      final session = SecureSessionService(
        storage: storage,
        tokenApi: tokenApi,
        now: () => DateTime.utc(2026, 12, 11),
      );
      await session.restore();
      adapter.handler = _acceptOnly('new-access');
      final client = build(session).client;

      final results = Future.wait(<Future<Object?>>[
        client.get('/me'),
        client.get('/practice/portfolio'),
        client.get('/practice/activity'),
      ]);
      await pumpEventQueue();
      expect(tokenApi.refreshCalls, 1);
      tokenApi.gate.complete();

      expect(await results, everyElement(<String, Object?>{'ok': true}));
      expect(tokenApi.refreshCalls, 1);
      expect(adapter.requests.map(authOf).toList()..sort(), <String>[
        'Bearer new-access',
        'Bearer new-access',
        'Bearer new-access',
        'Bearer old-access',
        'Bearer old-access',
        'Bearer old-access',
      ]);
      expect(storage.values[SecureKey.refreshToken], 'refresh-2');
    });
  });
}

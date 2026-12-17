import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/errors/app_exception.dart';
import 'package:foresight/core/security/secure_storage_service.dart';
import 'package:foresight/core/services/secure_session_service.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:foresight/core/utils/logger.dart';

import '../../helpers/fake_secure_storage_service.dart';
import '../../helpers/recording_logger.dart';

final _now = DateTime.utc(2026, 12, 11, 9);

AuthTokens _tokens(int n, {Duration lifetime = const Duration(minutes: 15)}) =>
    AuthTokens(
      accessToken: 'access-$n',
      refreshToken: 'refresh-$n',
      accessTokenExpiresAt: _now.add(lifetime),
    );

/// Token endpoints for tests: queue answers, optionally hold them.
final class _FakeTokenApi implements AuthTokenApi {
  /// Returned (or thrown, when an Object that is not AuthTokens) by refresh.
  Object refreshAnswer = _tokens(2);
  Completer<void>? refreshGate;
  final List<String> refreshCalls = <String>[];

  Object? logoutError;
  Completer<void>? logoutGate;
  final List<({String refreshToken, bool allDevices})> logoutCalls =
      <({String refreshToken, bool allDevices})>[];

  @override
  Future<AuthTokens> refresh(String refreshToken) async {
    refreshCalls.add(refreshToken);
    await refreshGate?.future;
    final answer = refreshAnswer;
    if (answer is AuthTokens) return answer;
    Error.throwWithStackTrace(answer, StackTrace.current);
  }

  @override
  Future<void> logout({
    required String refreshToken,
    required bool allDevices,
  }) async {
    logoutCalls.add((refreshToken: refreshToken, allDevices: allDevices));
    await logoutGate?.future;
    final error = logoutError;
    if (error != null) Error.throwWithStackTrace(error, StackTrace.current);
  }
}

Map<SecureKey, String> _stored(AuthTokens tokens) => <SecureKey, String>{
  SecureKey.accessToken: tokens.accessToken,
  SecureKey.refreshToken: tokens.refreshToken,
  SecureKey.accessTokenExpiresAt: tokens.accessTokenExpiresAt.toIso8601String(),
};

void main() {
  late FakeSecureStorageService storage;
  late _FakeTokenApi tokenApi;
  late RecordingLogger logger;
  late DateTime now;
  late SecureSessionService session;
  late List<SessionEvent> events;

  SecureSessionService build() {
    final created = SecureSessionService(
      storage: storage,
      tokenApi: tokenApi,
      logger: logger,
      now: () => now,
    );
    created.events.listen(events.add);
    return created;
  }

  setUp(() {
    storage = FakeSecureStorageService();
    tokenApi = _FakeTokenApi();
    logger = RecordingLogger();
    now = _now;
    events = <SessionEvent>[];
    session = build();
  });

  tearDown(() {
    // No token, in any flow of this file, may ever reach the logger.
    final logged = logger.lines.join('\n');
    for (final secret in <String>['access-', 'refresh-']) {
      expect(logged, isNot(contains(secret)));
    }
  });

  group('restore', () {
    test('a full store restores a signed-in session', () async {
      storage.values.addAll(_stored(_tokens(1)));

      await session.restore();

      expect(session.isAuthenticated, isTrue);
      expect(session.accessToken, 'access-1');
      expect(session.accessTokenExpiresWithin(Duration.zero), isFalse);
      await pumpEventQueue();
      expect(events, isEmpty);
    });

    test('an empty store means signed out', () async {
      await session.restore();

      expect(session.isAuthenticated, isFalse);
      expect(session.accessToken, isNull);
      expect(storage.deleted, isEmpty);
    });

    test('without a refresh token the stale keys are deleted', () async {
      storage.values
        ..addAll(_stored(_tokens(1)))
        ..remove(SecureKey.refreshToken);

      await session.restore();

      expect(session.isAuthenticated, isFalse);
      expect(storage.values, isEmpty);
    });

    test('an unreadable expiry counts as expired', () async {
      storage.values
        ..addAll(_stored(_tokens(1)))
        ..[SecureKey.accessTokenExpiresAt] = 'not a date';

      await session.restore();

      expect(session.isAuthenticated, isTrue);
      expect(session.accessTokenExpiresWithin(Duration.zero), isTrue);
    });

    test('a missing access token counts as expired', () async {
      storage.values
        ..addAll(_stored(_tokens(1)))
        ..remove(SecureKey.accessToken);

      await session.restore();

      expect(session.isAuthenticated, isTrue);
      expect(session.accessToken, isNull);
      expect(session.accessTokenExpiresWithin(Duration.zero), isTrue);
    });
  });

  group('signIn', () {
    test('persists all three keys, then emits signedIn', () async {
      await session.signIn(_tokens(1));

      expect(storage.values, _stored(_tokens(1)));
      expect(session.isAuthenticated, isTrue);
      expect(session.accessToken, 'access-1');
      await pumpEventQueue();
      expect(events, <SessionEvent>[SessionEvent.signedIn]);
    });

    test('a store failure throws, leaves nothing behind and stays signed '
        'out', () async {
      storage.failWrites = true;

      await expectLater(
        session.signIn(_tokens(1)),
        throwsA(isA<UnknownException>()),
      );

      expect(session.isAuthenticated, isFalse);
      expect(storage.values, isEmpty);
      await pumpEventQueue();
      expect(events, isEmpty);
    });

    test('a cleanup that fails too is logged without values', () async {
      storage
        ..failWrites = true
        ..failDeletes = true;

      await expectLater(
        session.signIn(_tokens(1)),
        throwsA(isA<UnknownException>()),
      );

      expect(logger.messagesAt(LogLevel.warning), <String>[
        for (final key in <String>[
          'accessToken',
          'refreshToken',
          'accessTokenExpiresAt',
        ])
          'stale session key not deleted (UnknownException) for $key',
      ]);
    });

    test('starts with every server flag off', () async {
      await session.signIn(_tokens(1));
      session.applyServerState(isPro: true);

      await session.signIn(_tokens(3));

      expect(session.isPro, isFalse);
    });
  });

  group('accessTokenExpiresWithin', () {
    test('compares the expiry with now plus the leeway', () async {
      await session.signIn(_tokens(1));
      const leeway = Duration(seconds: 30);

      now = _now.add(const Duration(minutes: 14));
      expect(session.accessTokenExpiresWithin(leeway), isFalse);

      now = _now.add(const Duration(minutes: 14, seconds: 30));
      expect(session.accessTokenExpiresWithin(leeway), isTrue);

      now = _now.add(const Duration(hours: 1));
      expect(session.accessTokenExpiresWithin(Duration.zero), isTrue);
    });

    test('is false when signed out', () {
      expect(session.accessTokenExpiresWithin(Duration.zero), isFalse);
    });
  });

  group('refreshTokens', () {
    setUp(() => session.signIn(_tokens(1)));

    test('rotates and persists both tokens', () async {
      expect(await session.refreshTokens(), isTrue);

      expect(tokenApi.refreshCalls, <String>['refresh-1']);
      expect(session.accessToken, 'access-2');
      expect(storage.values, _stored(_tokens(2)));
    });

    test('is single-flight: concurrent callers share one call', () async {
      tokenApi.refreshGate = Completer<void>();

      final first = session.refreshTokens();
      final second = session.refreshTokens();
      final third = session.refreshTokens();
      tokenApi.refreshGate!.complete();

      expect(await Future.wait(<Future<bool>>[first, second, third]), <bool>[
        true,
        true,
        true,
      ]);
      expect(tokenApi.refreshCalls, hasLength(1));

      // The next refresh is a new call with the rotated token.
      expect(await session.refreshTokens(), isTrue);
      expect(tokenApi.refreshCalls, <String>['refresh-1', 'refresh-2']);
    });

    for (final rejection in <AppException>[
      const UnauthorizedException(),
      const ServerException(statusCode: 403),
    ]) {
      test(
        '${rejection.runtimeType} wipes the session and emits expired',
        () async {
          tokenApi.refreshAnswer = rejection;
          session.applyServerState(isPro: true);

          expect(await session.refreshTokens(), isFalse);

          expect(session.isAuthenticated, isFalse);
          expect(session.accessToken, isNull);
          expect(session.isPro, isFalse);
          expect(storage.wipeCalls, 1);
          await pumpEventQueue();
          expect(events.last, SessionEvent.expired);
        },
      );
    }

    for (final failure in <Object>[
      const NetworkException(),
      const RequestTimeoutException(),
      const ServerException(statusCode: 503),
      const UnknownException(),
      StateError('unexpected'),
    ]) {
      test('${failure.runtimeType} keeps the session', () async {
        tokenApi.refreshAnswer = failure;

        expect(await session.refreshTokens(), isFalse);

        expect(session.isAuthenticated, isTrue);
        expect(session.accessToken, 'access-1');
        expect(storage.wipeCalls, 0);
        await pumpEventQueue();
        expect(events, <SessionEvent>[SessionEvent.signedIn]);
      });
    }

    test('signed out: no call, false', () async {
      await session.signOut();
      tokenApi.refreshCalls.clear();

      expect(await session.refreshTokens(), isFalse);
      expect(tokenApi.refreshCalls, isEmpty);
    });

    test('a refresh that ends after sign-out cannot sign back in', () async {
      tokenApi.refreshGate = Completer<void>();
      final refresh = session.refreshTokens();

      await session.signOut();
      tokenApi.refreshGate!.complete();

      expect(await refresh, isFalse);
      expect(session.isAuthenticated, isFalse);
      expect(storage.values, isEmpty);
    });

    test('a refresh asked for during sign-out is refused', () async {
      tokenApi.logoutGate = Completer<void>();
      final signingOut = session.signOut();

      final refreshed = await session.refreshTokens();
      tokenApi.logoutGate!.complete();
      await signingOut;

      expect(refreshed, isFalse);
      expect(tokenApi.refreshCalls, isEmpty);
      expect(session.isAuthenticated, isFalse);
      expect(storage.values, isEmpty);
    });

    test('a sign-out while new tokens are saved leaves none stored', () async {
      storage.writeGate = Completer<void>();
      final refresh = session.refreshTokens();
      await pumpEventQueue();

      await session.signOut();
      storage.writeGate!.complete();

      expect(await refresh, isFalse);
      expect(tokenApi.logoutCalls.single.refreshToken, 'refresh-2');
      expect(session.isAuthenticated, isFalse);
      expect(storage.values, isEmpty);
    });

    test('a rejection that ends after sign-out emits nothing more', () async {
      tokenApi
        ..refreshGate = Completer<void>()
        ..refreshAnswer = const UnauthorizedException();
      final refresh = session.refreshTokens();

      await session.signOut();
      tokenApi.refreshGate!.complete();

      expect(await refresh, isFalse);
      await pumpEventQueue();
      expect(events, <SessionEvent>[
        SessionEvent.signedIn,
        SessionEvent.signedOut,
      ]);
    });

    test('tokens that cannot be saved still work for this run', () async {
      storage.failWrites = true;

      expect(await session.refreshTokens(), isTrue);

      expect(session.accessToken, 'access-2');
      expect(logger.messagesAt(LogLevel.warning), <String>[
        'refreshed tokens not saved: UnknownException',
      ]);
    });
  });

  group('signOut', () {
    setUp(() => session.signIn(_tokens(1)));

    test('calls logout with the refresh token, wipes and emits', () async {
      await session.signOut();

      expect(tokenApi.logoutCalls, <({String refreshToken, bool allDevices})>[
        (refreshToken: 'refresh-1', allDevices: false),
      ]);
      expect(storage.wipeCalls, 1);
      expect(session.isAuthenticated, isFalse);
      await pumpEventQueue();
      expect(events.last, SessionEvent.signedOut);
    });

    test('is signed out from the moment it starts', () async {
      tokenApi.logoutGate = Completer<void>();
      final signingOut = session.signOut();

      expect(session.isAuthenticated, isFalse);
      expect(session.accessToken, isNull);
      expect(session.accessTokenExpiresWithin(Duration.zero), isFalse);

      tokenApi.logoutGate!.complete();
      await signingOut;
      expect(tokenApi.logoutCalls.single.refreshToken, 'refresh-1');
    });

    test('allDevices calls logout-all', () async {
      await session.signOut(allDevices: true);

      expect(tokenApi.logoutCalls.single.allDevices, isTrue);
    });

    test('wipes even when logout fails', () async {
      tokenApi.logoutError = const NetworkException();

      await session.signOut();

      expect(storage.wipeCalls, 1);
      expect(session.isAuthenticated, isFalse);
      await pumpEventQueue();
      expect(events.last, SessionEvent.signedOut);
      expect(logger.messagesAt(LogLevel.warning), <String>[
        'logout call failed: NetworkException',
      ]);
    });

    test('never waits more than 5 s for the logout call', () {
      fakeAsync((async) {
        tokenApi.logoutGate = Completer<void>();
        var done = false;
        unawaited(session.signOut().then((_) => done = true));

        async.elapse(const Duration(seconds: 4));
        expect(done, isFalse);

        async.elapse(const Duration(seconds: 2));
        expect(done, isTrue);
        expect(session.isAuthenticated, isFalse);
      });
    });

    test('when already signed out: no call, still wipes and emits', () async {
      await session.signOut();
      tokenApi.logoutCalls.clear();

      await session.signOut();

      expect(tokenApi.logoutCalls, isEmpty);
      expect(storage.wipeCalls, 2);
      await pumpEventQueue();
      expect(events.last, SessionEvent.signedOut);
    });
  });

  group('applyServerState', () {
    test('mirrors the server and leaves null arguments unchanged', () async {
      await session.signIn(_tokens(1));

      session
        ..applyServerState(
          hasAcceptedCurrentDisclosures: true,
          isRealMoneyEligible: true,
          isPro: true,
        )
        ..applyServerState(isPro: false);

      expect(session.hasAcceptedCurrentDisclosures, isTrue);
      expect(session.isRealMoneyEligible, isTrue);
      expect(session.isPro, isFalse);
    });

    test('resets on sign-out', () async {
      await session.signIn(_tokens(1));
      session.applyServerState(
        hasAcceptedCurrentDisclosures: true,
        isRealMoneyEligible: true,
        isPro: true,
      );

      await session.signOut();

      expect(session.hasAcceptedCurrentDisclosures, isFalse);
      expect(session.isRealMoneyEligible, isFalse);
      expect(session.isPro, isFalse);
    });

    test('is ignored while signed out', () {
      session.applyServerState(isPro: true, isRealMoneyEligible: true);

      expect(session.isPro, isFalse);
      expect(session.isRealMoneyEligible, isFalse);
    });

    test('flags are never persisted', () async {
      await session.signIn(_tokens(1));
      session.applyServerState(isPro: true);

      expect(storage.values.keys, isNot(contains(SecureKey.appLockEnabled)));
      expect(storage.values, _stored(_tokens(1)));
    });
  });

  group('events', () {
    test('is a broadcast stream', () async {
      final second = <SessionEvent>[];
      session.events.listen(second.add);

      await session.signIn(_tokens(1));
      await pumpEventQueue();

      await pumpEventQueue();
      expect(events, <SessionEvent>[SessionEvent.signedIn]);
      expect(second, <SessionEvent>[SessionEvent.signedIn]);
    });
  });
}

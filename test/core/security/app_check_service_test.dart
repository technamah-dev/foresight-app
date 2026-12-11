import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/security/app_check_service.dart';
import 'package:foresight/core/utils/logger.dart';

import '../../helpers/recording_logger.dart';

/// App Check gateway for tests.
final class _FakeGateway implements AppCheckGateway {
  Object? activateError;
  Object? tokenError;
  String? token = 'app-check-token-1';

  /// When set, getToken waits for it.
  Completer<void>? tokenGate;

  final List<bool> activations = <bool>[];
  int getTokenCalls = 0;

  @override
  Future<void> activate({required bool useDebugProvider}) async {
    activations.add(useDebugProvider);
    final error = activateError;
    if (error != null) Error.throwWithStackTrace(error, StackTrace.current);
  }

  @override
  Future<String?> getToken() async {
    getTokenCalls++;
    await tokenGate?.future;
    final error = tokenError;
    if (error != null) Error.throwWithStackTrace(error, StackTrace.current);
    return token;
  }
}

void main() {
  late _FakeGateway gateway;
  late RecordingLogger logger;

  FirebaseAppCheckService build({bool useDebugProvider = true}) =>
      FirebaseAppCheckService(
        gateway: gateway,
        logger: logger,
        useDebugProvider: useDebugProvider,
      );

  setUp(() {
    gateway = _FakeGateway();
    logger = RecordingLogger();
  });

  tearDown(() {
    expect(logger.lines.join(), isNot(contains('app-check-token')));
  });

  group('AppCheckConfig', () {
    test('carries the per-flavour switch', () {
      expect(const AppCheckConfig(enabled: true).enabled, isTrue);
      expect(const AppCheckConfig(enabled: false).enabled, isFalse);
    });
  });

  group('DisabledAppCheckService', () {
    test('is disabled and never has a token', () async {
      const service = DisabledAppCheckService();
      await service.activate();

      expect(service.status, AppCheckStatus.disabled);
      expect(await service.getToken(), isNull);
    });
  });

  group('FirebaseAppCheckService', () {
    test('starts disabled and gives no token before activation', () async {
      final service = build();

      expect(service.status, AppCheckStatus.disabled);
      expect(await service.getToken(), isNull);
      expect(gateway.getTokenCalls, 0);
    });

    test(
      'activation success makes it active, debug flag passed through',
      () async {
        final debug = build();
        await debug.activate();
        final release = build(useDebugProvider: false);
        await release.activate();

        expect(debug.status, AppCheckStatus.active);
        expect(release.status, AppCheckStatus.active);
        expect(gateway.activations, <bool>[true, false]);
        expect(logger.messagesAt(LogLevel.info), <String>[
          'app check active (debug)',
          'app check active (play integrity)',
        ]);
      },
    );

    test(
      'activation failure sets failed, never throws, gives no token',
      () async {
        gateway.activateError = StateError('no firebase app');
        final service = build();

        await service.activate();

        expect(service.status, AppCheckStatus.failed);
        expect(await service.getToken(), isNull);
        expect(logger.messagesAt(LogLevel.warning), <String>[
          'app check activation failed: StateError',
        ]);
      },
    );

    test('returns the token when active', () async {
      final service = build();
      await service.activate();

      expect(await service.getToken(), 'app-check-token-1');
    });

    test('a failing token call returns null and logs the type only', () async {
      gateway.tokenError = Exception('device detail');
      final service = build();
      await service.activate();

      expect(await service.getToken(), isNull);
      expect(logger.messagesAt(LogLevel.warning), <String>[
        'app check token unavailable: _Exception',
      ]);
      expect(logger.lines.join(), isNot(contains('device detail')));
    });

    test('a slow token returns null after 5 s', () {
      fakeAsync((async) {
        gateway.tokenGate = Completer<void>();
        final service = build();
        unawaited(service.activate());
        async.flushMicrotasks();

        String? token = 'unset';
        var done = false;
        unawaited(
          service.getToken().then((value) {
            token = value;
            done = true;
          }),
        );

        async.elapse(const Duration(milliseconds: 4999));
        expect(done, isFalse);

        async.elapse(const Duration(milliseconds: 2));
        expect(done, isTrue);
        expect(token, isNull);
        expect(logger.messagesAt(LogLevel.warning), <String>[
          'app check token timed out',
        ]);
      });
    });

    test('the default gateway and provider choice need no plugin to build', () {
      expect(FirebaseAppCheckService().status, AppCheckStatus.disabled);
      expect(const FirebaseAppCheckGateway(), isA<AppCheckGateway>());
    });
  });
}

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/startup/firebase_startup.dart';
import 'package:foresight/core/utils/logger.dart';

import '../../helpers/recording_logger.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('FirebaseStartup.initialize', () {
    late RecordingLogger logger;
    late int calls;

    setUp(() {
      logger = RecordingLogger();
      calls = 0;
    });

    Future<void> count() async => calls++;

    for (final platform in TargetPlatform.values) {
      if (platform == TargetPlatform.android) continue;

      test('${platform.name}: false, without calling Firebase', () async {
        final ready = await FirebaseStartup(
          initializeApp: count,
          platform: platform,
        ).initialize(logger: logger);

        expect(ready, isFalse);
        expect(calls, 0);
        expect(logger.messagesAt(LogLevel.warning), isEmpty);
      });
    }

    test('android: starts Firebase once and returns true', () async {
      final ready = await FirebaseStartup(
        initializeApp: count,
        platform: TargetPlatform.android,
      ).initialize(logger: logger);

      expect(ready, isTrue);
      expect(calls, 1);
      expect(logger.messagesAt(LogLevel.warning), isEmpty);
    });

    test('android: a failure returns false with one warning that names only '
        'its type', () async {
      final ready = await FirebaseStartup(
        initializeApp: () async => throw StateError('device 0123-SECRET'),
        platform: TargetPlatform.android,
      ).initialize(logger: logger);

      expect(ready, isFalse);
      expect(logger.messagesAt(LogLevel.warning), <String>[
        'firebase failed to start: StateError',
      ]);
      expect(logger.lines.join('\n'), isNot(contains('SECRET')));
    });

    test('android: a synchronous throw is caught too', () async {
      final ready = await FirebaseStartup(
        initializeApp: () => throw UnsupportedError('no'),
        platform: TargetPlatform.android,
      ).initialize(logger: logger);

      expect(ready, isFalse);
      expect(logger.messagesAt(LogLevel.warning), hasLength(1));
    });

    test('defaults to the current platform, read when it runs', () async {
      const startup = FirebaseStartup(initializeApp: _neverCalled);
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      expect(await startup.initialize(logger: logger), isFalse);
    });

    test("defaults to Firebase's own initializer (no plugin under flutter "
        'test: false and one warning)', () async {
      final ready = await const FirebaseStartup(
        platform: TargetPlatform.android,
      ).initialize(logger: logger);

      expect(ready, isFalse);
      expect(logger.messagesAt(LogLevel.warning), hasLength(1));
    });
  });
}

Future<void> _neverCalled() => fail('Firebase must not start on iOS');

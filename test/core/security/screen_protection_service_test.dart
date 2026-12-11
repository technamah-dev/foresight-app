import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/security/screen_protection_service.dart';
import 'package:foresight/core/utils/logger.dart';

import '../../helpers/recording_logger.dart';

const _channel = MethodChannel('foresight/screen_protection');

MethodCall _setSecure({required bool enabled}) =>
    MethodCall('setSecure', <String, Object?>{'enabled': enabled});

Matcher _isCall(MethodCall expected) => isA<MethodCall>()
    .having((call) => call.method, 'method', expected.method)
    .having((call) => call.arguments, 'arguments', expected.arguments);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late List<MethodCall> calls;
  late RecordingLogger logger;
  late bool fail;

  setUp(() {
    calls = <MethodCall>[];
    logger = RecordingLogger();
    fail = false;
    messenger.setMockMethodCallHandler(_channel, (call) async {
      calls.add(call);
      if (fail) throw PlatformException(code: 'window_missing');
      return null;
    });
  });

  tearDown(() => messenger.setMockMethodCallHandler(_channel, null));

  MethodChannelScreenProtectionService build({
    TargetPlatform platform = TargetPlatform.android,
  }) =>
      MethodChannelScreenProtectionService(logger: logger, platform: platform);

  test('the first acquire turns FLAG_SECURE on', () async {
    final service = build();
    expect(service.isProtected, isFalse);

    await service.acquire();

    expect(service.isProtected, isTrue);
    expect(calls, [_isCall(_setSecure(enabled: true))]);
  });

  test(
    'a nested acquire makes no call; the last release turns it off',
    () async {
      final service = build();

      await service.acquire();
      await service.acquire();
      expect(calls, hasLength(1));

      await service.release();
      expect(service.isProtected, isTrue);
      expect(calls, hasLength(1));

      await service.release();
      expect(service.isProtected, isFalse);
      expect(calls, [
        _isCall(_setSecure(enabled: true)),
        _isCall(_setSecure(enabled: false)),
      ]);
    },
  );

  test(
    'an extra release is ignored and the count never goes negative',
    () async {
      final service = build();

      await service.release();
      expect(calls, isEmpty);

      await service.acquire();
      await service.release();
      await service.release();
      await service.acquire();

      expect(service.isProtected, isTrue);
      expect(calls, [
        _isCall(_setSecure(enabled: true)),
        _isCall(_setSecure(enabled: false)),
        _isCall(_setSecure(enabled: true)),
      ]);
    },
  );

  test('other platforms only count; the channel is never called', () async {
    for (final platform in <TargetPlatform>[
      TargetPlatform.iOS,
      TargetPlatform.macOS,
      TargetPlatform.linux,
    ]) {
      final service = build(platform: platform);

      await service.acquire();
      expect(service.isProtected, isTrue, reason: '$platform');
      await service.release();
      expect(service.isProtected, isFalse, reason: '$platform');
    }

    expect(calls, isEmpty);
  });

  test('a PlatformException is logged and swallowed', () async {
    fail = true;
    final service = build();

    await service.acquire();
    await service.release();

    expect(service.isProtected, isFalse);
    expect(calls, hasLength(2));
    expect(logger.messagesAt(LogLevel.warning), <String>[
      'screen protection failed: PlatformException',
      'screen protection failed: PlatformException',
    ]);
  });

  test('a missing native handler is logged and swallowed', () async {
    messenger.setMockMethodCallHandler(_channel, null);
    final service = build();

    await service.acquire();

    expect(service.isProtected, isTrue);
    expect(logger.messagesAt(LogLevel.warning), <String>[
      'screen protection failed: MissingPluginException',
    ]);
  });

  test('defaults to the real channel and the current platform', () async {
    // flutter test reports Android.
    final service = MethodChannelScreenProtectionService();

    await service.acquire();
    expect(calls, [_isCall(_setSecure(enabled: true))]);

    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      final onIos = MethodChannelScreenProtectionService();
      await onIos.acquire();
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
    expect(calls, hasLength(1));
  });
}

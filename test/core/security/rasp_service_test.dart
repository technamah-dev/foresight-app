import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/security/rasp_service.dart';
import 'package:foresight/core/utils/logger.dart';
import 'package:freerasp/freerasp.dart';

import '../../helpers/recording_logger.dart';

final String _hash = base64.encode(List<int>.filled(32, 1));

const _mail = 'security@example.com';

RaspConfig _android({
  String? mail = _mail,
  String packageName = 'com.technamah.foresight.dev',
  List<String>? hashes,
  bool isProd = false,
}) => RaspConfig(
  androidPackageName: packageName,
  iosBundleIds: const <String>['com.technamah.foresight.dev'],
  watcherMail: mail,
  androidCertificateHashes: hashes ?? <String>[_hash],
  isProd: isProd,
);

RaspConfig _ios({
  String? mail = _mail,
  String? teamId = 'TEAMID1234',
  List<String> bundleIds = const <String>['com.technamah.foresight.dev'],
}) => RaspConfig(
  androidPackageName: 'com.technamah.foresight.dev',
  iosBundleIds: bundleIds,
  watcherMail: mail,
  iosTeamId: teamId,
);

/// Talsec seam for tests: records the order of calls.
final class _FakeTalsec implements TalsecGateway {
  final List<String> calls = <String>[];
  ThreatCallback? callback;
  TalsecConfig? config;
  Object? startError;

  @override
  Future<void> attachListener(ThreatCallback callback) async {
    calls.add('attachListener');
    this.callback = callback;
  }

  @override
  Future<void> start(TalsecConfig config) async {
    calls.add('start');
    this.config = config;
    final error = startError;
    if (error != null) Error.throwWithStackTrace(error, StackTrace.current);
  }
}

final class _RecordingReporter implements SecurityEventReporter {
  final List<SecuritySignal> reported = <SecuritySignal>[];
  Object? error;

  @override
  Future<void> report(SecuritySignal signal) async {
    reported.add(signal);
    final failure = error;
    if (failure != null) {
      Error.throwWithStackTrace(failure, StackTrace.current);
    }
  }
}

/// Every callback the service maps, with the signal it must produce.
final Map<SecuritySignal, VoidCallback? Function(ThreatCallback)> _mapped =
    <SecuritySignal, VoidCallback? Function(ThreatCallback)>{
      SecuritySignal.privilegedAccess: (c) => c.onPrivilegedAccess,
      SecuritySignal.debugger: (c) => c.onDebug,
      SecuritySignal.simulator: (c) => c.onSimulator,
      SecuritySignal.hooks: (c) => c.onHooks,
      SecuritySignal.appIntegrity: (c) => c.onAppIntegrity,
      SecuritySignal.unofficialStore: (c) => c.onUnofficialStore,
      SecuritySignal.deviceBinding: (c) => c.onDeviceBinding,
      SecuritySignal.obfuscationIssues: (c) => c.onObfuscationIssues,
      SecuritySignal.devMode: (c) => c.onDevMode,
      SecuritySignal.adbEnabled: (c) => c.onAdbEnabled,
      SecuritySignal.passcodeNotSet: (c) => c.onPasscode,
      SecuritySignal.secureHardwareNotAvailable: (c) =>
          c.onSecureHardwareNotAvailable,
      SecuritySignal.bootloader: (c) => c.onBootloader,
      SecuritySignal.automation: (c) => c.onAutomation,
      SecuritySignal.multiInstance: (c) => c.onMultiInstance,
      SecuritySignal.screenshot: (c) => c.onScreenshot,
      SecuritySignal.screenRecording: (c) => c.onScreenRecording,
      SecuritySignal.systemVpn: (c) => c.onSystemVPN,
    };

void main() {
  group('RaspConfig.isConfiguredFor', () {
    test('Android needs mail, package name and valid hashes', () {
      expect(_android().isConfiguredFor(TargetPlatform.android), isTrue);

      final incomplete = <String, RaspConfig>{
        'no mail': _android(mail: null),
        'blank mail': _android(mail: '  '),
        'no package name': _android(packageName: ''),
        'no hashes': _android(hashes: const <String>[]),
        'bad hash': _android(hashes: <String>[_hash, 'not base64!']),
        'short hash': _android(
          hashes: <String>[base64.encode(List<int>.filled(20, 1))],
        ),
      };
      for (final MapEntry(key: name, value: config) in incomplete.entries) {
        expect(
          config.isConfiguredFor(TargetPlatform.android),
          isFalse,
          reason: name,
        );
      }
    });

    test('iOS needs mail, a team id and bundle ids', () {
      expect(_ios().isConfiguredFor(TargetPlatform.iOS), isTrue);

      final incomplete = <String, RaspConfig>{
        'no mail': _ios(mail: null),
        'no team id': _ios(teamId: null),
        'blank team id': _ios(teamId: ' '),
        'no bundle ids': _ios(bundleIds: const <String>[]),
        'empty bundle id': _ios(bundleIds: const <String>['']),
      };
      for (final MapEntry(key: name, value: config) in incomplete.entries) {
        expect(
          config.isConfiguredFor(TargetPlatform.iOS),
          isFalse,
          reason: name,
        );
      }
    });

    test('an Android config is not an iOS config and vice versa', () {
      expect(_android().isConfiguredFor(TargetPlatform.iOS), isFalse);
      expect(_ios().isConfiguredFor(TargetPlatform.android), isFalse);
    });

    test('every other platform is never configured', () {
      for (final platform in <TargetPlatform>[
        TargetPlatform.fuchsia,
        TargetPlatform.linux,
        TargetPlatform.macOS,
        TargetPlatform.windows,
      ]) {
        expect(_android().isConfiguredFor(platform), isFalse);
      }
    });

    test('isProd follows the build mode by default', () {
      const config = RaspConfig(
        androidPackageName: 'com.technamah.foresight',
        iosBundleIds: <String>['com.technamah.foresight'],
      );
      expect(config.isProd, kReleaseMode);
      expect(config.watcherMail, isNull);
      expect(config.androidCertificateHashes, isEmpty);
      expect(config.iosTeamId, isNull);
    });
  });

  group('FreeRaspService', () {
    late _FakeTalsec talsec;
    late _RecordingReporter reporter;
    late RecordingLogger logger;

    FreeRaspService build(
      RaspConfig config, {
      TargetPlatform platform = TargetPlatform.android,
    }) => FreeRaspService(
      config: config,
      reporter: reporter,
      gateway: talsec,
      logger: logger,
      platform: platform,
    );

    setUp(() {
      talsec = _FakeTalsec();
      reporter = _RecordingReporter();
      logger = RecordingLogger();
    });

    test('not configured: never touches Talsec', () async {
      final service = build(_android(mail: null));

      await service.start();

      expect(service.status, RaspStatus.notConfigured);
      expect(talsec.calls, isEmpty);
      expect(logger.messagesAt(LogLevel.info), <String>[
        'rasp not configured for android',
      ]);
    });

    test('configured on Android: attaches the listener, then starts', () async {
      final service = build(_android(isProd: true));

      await service.start();

      expect(service.status, RaspStatus.running);
      expect(talsec.calls, <String>['attachListener', 'start']);
      final config = talsec.config!;
      expect(config.watcherMail, _mail);
      expect(config.isProd, isTrue);
      expect(config.killOnBypass, isFalse);
      expect(config.androidConfig!.packageName, 'com.technamah.foresight.dev');
      expect(config.androidConfig!.certificateHashes, <String>[_hash]);
      expect(config.iosConfig, isNull);
    });

    test('configured on iOS: only the iOS config is sent', () async {
      final service = build(_ios(), platform: TargetPlatform.iOS);

      await service.start();

      expect(service.status, RaspStatus.running);
      final config = talsec.config!;
      expect(config.androidConfig, isNull);
      expect(config.iosConfig!.appTeamId, 'TEAMID1234');
      expect(config.iosConfig!.appBundleIds, <String>[
        'com.technamah.foresight.dev',
      ]);
    });

    test('defaults to the current platform', () async {
      // flutter test reports Android.
      final onAndroid = FreeRaspService(
        config: _android(),
        reporter: reporter,
        gateway: talsec,
        logger: logger,
      );
      await onAndroid.start();
      expect(onAndroid.status, RaspStatus.running);

      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      try {
        final onIos = FreeRaspService(
          config: _android(),
          reporter: reporter,
          gateway: _FakeTalsec(),
          logger: logger,
        );
        await onIos.start();
        expect(onIos.status, RaspStatus.notConfigured);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });

    test('a second start does nothing while running', () async {
      final service = build(_android());

      await service.start();
      await service.start();

      expect(talsec.calls, <String>['attachListener', 'start']);
    });

    test('a failing start sets failed and never throws', () async {
      talsec.startError = StateError('native side missing');
      final service = build(_android());

      await service.start();

      expect(service.status, RaspStatus.failed);
      expect(logger.messagesAt(LogLevel.warning), <String>[
        'rasp failed to start: StateError',
      ]);
    });

    test('maps every handled callback to its signal', () async {
      final service = build(_android());
      await service.start();
      final callback = talsec.callback!;
      final seen = <SecuritySignal>[];
      service.signals.listen(seen.add);

      expect(
        _mapped.keys.toSet(),
        SecuritySignal.values.toSet(),
        reason: 'every SecuritySignal has a callback',
      );
      for (final MapEntry(key: signal, value: pick) in _mapped.entries) {
        final handler = pick(callback);
        expect(handler, isNotNull, reason: '$signal');
        handler!();
      }
      await pumpEventQueue();

      expect(seen, _mapped.keys.toList());
      expect(service.detected, _mapped.keys.toSet());
      expect(reporter.reported, _mapped.keys.toList());
    });

    test('ignored callbacks produce nothing', () async {
      final service = build(_android());
      await service.start();
      final callback = talsec.callback!;

      expect(callback.onMalware, isNull);
      expect(callback.onDeviceID, isNull);
      expect(callback.onUnsecureWifi, isNull);
      expect(callback.onTimeSpoofing, isNull);
      expect(callback.onLocationSpoofing, isNull);
      expect(callback.onOngoingCall, isNull);
      expect(service.detected, isEmpty);
    });

    test('a repeated signal is emitted and reported once', () async {
      final service = build(_android());
      await service.start();
      final seen = <SecuritySignal>[];
      service.signals.listen(seen.add);

      talsec.callback!.onDebug!();
      talsec.callback!.onDebug!();
      await pumpEventQueue();

      expect(seen, <SecuritySignal>[SecuritySignal.debugger]);
      expect(reporter.reported, <SecuritySignal>[SecuritySignal.debugger]);
    });

    test('isCompromised only for the compromising signals', () async {
      expect(compromisingSignals, <SecuritySignal>{
        SecuritySignal.privilegedAccess,
        SecuritySignal.debugger,
        SecuritySignal.hooks,
        SecuritySignal.appIntegrity,
      });
      for (final signal in SecuritySignal.values) {
        final service = build(_android());
        await service.start();
        _mapped[signal]!(talsec.callback!)!();

        expect(
          service.isCompromised,
          compromisingSignals.contains(signal),
          reason: '$signal',
        );
      }
    });

    test('detected cannot be changed from outside', () async {
      final service = build(_android());

      expect(
        () => service.detected.add(SecuritySignal.hooks),
        throwsUnsupportedError,
      );
    });

    test('a failing reporter is logged and swallowed', () async {
      reporter.error = StateError('offline');
      final service = build(_android());
      await service.start();

      talsec.callback!.onHooks!();
      await pumpEventQueue();

      expect(service.detected, <SecuritySignal>{SecuritySignal.hooks});
      expect(logger.messagesAt(LogLevel.warning), <String>[
        'security signal report failed: StateError',
      ]);
    });
  });

  group('NoopRaspService', () {
    test('is not configured and detects nothing', () async {
      const service = NoopRaspService();
      await service.start();

      expect(service.status, RaspStatus.notConfigured);
      expect(service.detected, isEmpty);
      expect(service.isCompromised, isFalse);
      expect(await service.signals.isEmpty, isTrue);
    });
  });

  group('LoggingSecurityEventReporter', () {
    test('logs the signal name only, as a warning', () async {
      final logger = RecordingLogger();

      await LoggingSecurityEventReporter(logger: logger)
          .report(SecuritySignal.privilegedAccess);

      expect(logger.messagesAt(LogLevel.warning), <String>[
        'security signal: privilegedAccess',
      ]);
    });

    test('the default gateway builds without the plugin', () {
      expect(const FreeRaspTalsecGateway(), isA<TalsecGateway>());
    });
  });
}

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:foresight/core/utils/logger.dart';
import 'package:freerasp/freerasp.dart';

/// Runtime threats reported by RASP. Phase 1 reports and warns; it never
/// blocks practice features.
enum SecuritySignal {
  /// Root or jailbreak.
  privilegedAccess,
  debugger,

  /// Emulator or simulator.
  simulator,

  /// Frida, Xposed and similar.
  hooks,

  /// Tampered or re-signed app.
  appIntegrity,
  unofficialStore,
  deviceBinding,
  obfuscationIssues,
  devMode,
  adbEnabled,
  passcodeNotSet,
  secureHardwareNotAvailable,
  bootloader,
  automation,
  multiInstance,
  screenshot,
  screenRecording,
  systemVpn,
}

/// Signals that make [RaspService.isCompromised] true. In Phase 1 this means:
/// warn the user, report it, and disable Pro purchases (Sprint 5). Phase 2
/// blocks real-money actions.
const Set<SecuritySignal> compromisingSignals = <SecuritySignal>{
  SecuritySignal.privilegedAccess,
  SecuritySignal.debugger,
  SecuritySignal.hooks,
  SecuritySignal.appIntegrity,
};

enum RaspStatus {
  /// The RASP configuration for this platform is incomplete; nothing runs.
  notConfigured,
  running,
  failed,
}

abstract interface class RaspService {
  RaspStatus get status;

  /// Starts monitoring. Never throws; safe to call without awaiting.
  Future<void> start();

  /// Every signal seen since [start], without duplicates.
  Set<SecuritySignal> get detected;

  /// Broadcast stream; each signal is emitted the first time it is seen.
  Stream<SecuritySignal> get signals;

  /// True when [detected] contains any of [compromisingSignals].
  bool get isCompromised;
}

/// Sends a signal to the backend. The endpoint is not part of the backend
/// contract yet (build spec section 7), so the Sprint 1 implementation only
/// logs the signal name.
abstract interface class SecurityEventReporter {
  /// Never throws.
  Future<void> report(SecuritySignal signal);
}

/// freeRASP settings for one flavour, read from `Env`.
final class RaspConfig {
  const RaspConfig({
    required this.androidPackageName,
    required this.iosBundleIds,
    this.watcherMail,
    this.androidCertificateHashes = const <String>[],
    this.iosTeamId,
    this.isProd = kReleaseMode,
  });

  final String androidPackageName;
  final List<String> iosBundleIds;

  /// Receives Talsec's security reports. TODO(owner): not decided yet.
  final String? watcherMail;

  /// base64 SHA-256 of each signing certificate (debug keystore, Play App
  /// Signing key). TODO(owner): not provided yet.
  final List<String> androidCertificateHashes;

  /// TODO(owner): Apple Team ID, only when iOS is in scope.
  final String? iosTeamId;
  final bool isProd;

  /// Android: non-empty watcherMail, non-empty package name, at least one
  /// hash and every hash base64 of exactly 32 bytes. iOS: watcherMail, a
  /// team id and at least one bundle id. Any other platform: false.
  bool isConfiguredFor(TargetPlatform platform) {
    final mail = watcherMail;
    if (mail == null || mail.trim().isEmpty) return false;
    return switch (platform) {
      TargetPlatform.android =>
        androidPackageName.isNotEmpty &&
            androidCertificateHashes.isNotEmpty &&
            androidCertificateHashes.every(_isSha256Base64),
      TargetPlatform.iOS =>
        (iosTeamId?.trim().isNotEmpty ?? false) &&
            iosBundleIds.isNotEmpty &&
            iosBundleIds.every((id) => id.isNotEmpty),
      _ => false,
    };
  }

  static bool _isSha256Base64(String hash) {
    try {
      return base64.decode(hash).length == 32;
    } on FormatException {
      return false;
    }
  }
}

/// Seam over Talsec.instance so tests need no plugin.
abstract interface class TalsecGateway {
  Future<void> attachListener(ThreatCallback callback);

  Future<void> start(TalsecConfig config);
}

final class FreeRaspTalsecGateway implements TalsecGateway {
  const FreeRaspTalsecGateway();

  // Platform one-liners: covered by the manual device check, not unit tests.
  @override
  Future<void> attachListener(ThreatCallback callback) =>
      Talsec.instance.attachListener(callback);

  @override
  Future<void> start(TalsecConfig config) => Talsec.instance.start(config);
}

final class FreeRaspService implements RaspService {
  FreeRaspService({
    required RaspConfig config,
    required SecurityEventReporter reporter,
    TalsecGateway gateway = const FreeRaspTalsecGateway(),
    AppLogger logger = const SilentLogger(),
    TargetPlatform? platform,
  }) : _config = config,
       _reporter = reporter,
       _gateway = gateway,
       _logger = logger,
       _platform = platform ?? defaultTargetPlatform;

  final RaspConfig _config;
  final SecurityEventReporter _reporter;
  final TalsecGateway _gateway;
  final AppLogger _logger;
  final TargetPlatform _platform;

  final Set<SecuritySignal> _detected = <SecuritySignal>{};
  final StreamController<SecuritySignal> _signals =
      StreamController<SecuritySignal>.broadcast();

  RaspStatus _status = RaspStatus.notConfigured;

  @override
  RaspStatus get status => _status;

  @override
  Set<SecuritySignal> get detected => Set.unmodifiable(_detected);

  @override
  Stream<SecuritySignal> get signals => _signals.stream;

  @override
  bool get isCompromised => _detected.any(compromisingSignals.contains);

  @override
  Future<void> start() async {
    if (_status == RaspStatus.running) return;
    if (!_config.isConfiguredFor(_platform)) {
      _status = RaspStatus.notConfigured;
      _logger.info('rasp not configured for ${_platform.name}');
      return;
    }
    try {
      final config = _buildConfig();
      await _gateway.attachListener(_buildCallback());
      await _gateway.start(config);
      _status = RaspStatus.running;
      _logger.info('rasp running');
    } on Object catch (error) {
      _status = RaspStatus.failed;
      _logger.warning('rasp failed to start: ${error.runtimeType}');
    }
  }

  // isConfiguredFor has already checked every value used here.
  TalsecConfig _buildConfig() => TalsecConfig(
    watcherMail: _config.watcherMail!,
    isProd: _config.isProd,
    androidConfig: _platform == TargetPlatform.android
        ? AndroidConfig(
            packageName: _config.androidPackageName,
            certificateHashes: _config.androidCertificateHashes,
          )
        : null,
    iosConfig: _platform == TargetPlatform.iOS
        ? IOSConfig(
            appBundleIds: _config.iosBundleIds,
            appTeamId: _config.iosTeamId!,
          )
        : null,
  );

  // onMalware, onDeviceID, onUnsecureWifi, onTimeSpoofing, onLocationSpoofing
  // and onOngoingCall are deliberately not handled.
  ThreatCallback _buildCallback() => ThreatCallback(
    onPrivilegedAccess: () => _onSignal(SecuritySignal.privilegedAccess),
    onDebug: () => _onSignal(SecuritySignal.debugger),
    onSimulator: () => _onSignal(SecuritySignal.simulator),
    onHooks: () => _onSignal(SecuritySignal.hooks),
    onAppIntegrity: () => _onSignal(SecuritySignal.appIntegrity),
    onUnofficialStore: () => _onSignal(SecuritySignal.unofficialStore),
    onDeviceBinding: () => _onSignal(SecuritySignal.deviceBinding),
    onObfuscationIssues: () => _onSignal(SecuritySignal.obfuscationIssues),
    onDevMode: () => _onSignal(SecuritySignal.devMode),
    onAdbEnabled: () => _onSignal(SecuritySignal.adbEnabled),
    onPasscode: () => _onSignal(SecuritySignal.passcodeNotSet),
    onSecureHardwareNotAvailable: () =>
        _onSignal(SecuritySignal.secureHardwareNotAvailable),
    onBootloader: () => _onSignal(SecuritySignal.bootloader),
    onAutomation: () => _onSignal(SecuritySignal.automation),
    onMultiInstance: () => _onSignal(SecuritySignal.multiInstance),
    onScreenshot: () => _onSignal(SecuritySignal.screenshot),
    onScreenRecording: () => _onSignal(SecuritySignal.screenRecording),
    onSystemVPN: () => _onSignal(SecuritySignal.systemVpn),
  );

  void _onSignal(SecuritySignal signal) {
    if (!_detected.add(signal)) return;
    _signals.add(signal);
    unawaited(_report(signal));
  }

  Future<void> _report(SecuritySignal signal) async {
    try {
      await _reporter.report(signal);
    } on Object catch (error) {
      _logger.warning('security signal report failed: ${error.runtimeType}');
    }
  }
}

/// Used where RASP cannot run at all.
final class NoopRaspService implements RaspService {
  const NoopRaspService();

  @override
  RaspStatus get status => RaspStatus.notConfigured;

  @override
  Future<void> start() async {}

  @override
  Set<SecuritySignal> get detected => const <SecuritySignal>{};

  @override
  Stream<SecuritySignal> get signals => const Stream<SecuritySignal>.empty();

  @override
  bool get isCompromised => false;
}

final class LoggingSecurityEventReporter implements SecurityEventReporter {
  const LoggingSecurityEventReporter({AppLogger logger = const SilentLogger()})
    : _logger = logger;

  final AppLogger _logger;

  // TODO(backend): POST the signal once an endpoint exists in the backend
  // contract (build spec section 7 has none yet).
  @override
  Future<void> report(SecuritySignal signal) async {
    _logger.warning('security signal: ${signal.name}');
  }
}

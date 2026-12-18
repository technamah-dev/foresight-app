import 'package:foresight/app/startup/app_services.dart';
import 'package:foresight/core/config/env.dart';
import 'package:foresight/core/network/api_client.dart';
import 'package:foresight/core/network/connection_monitor.dart';
import 'package:foresight/core/security/app_check_service.dart';
import 'package:foresight/core/security/app_lock_service.dart';
import 'package:foresight/core/security/biometric_service.dart';
import 'package:foresight/core/security/rasp_service.dart';
import 'package:foresight/core/security/screen_protection_service.dart';
import 'package:foresight/core/security/secure_storage_service.dart';
import 'package:foresight/core/services/purchases_service.dart';
import 'package:foresight/core/services/push_service.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:foresight/core/services/theme_service.dart';
import 'package:foresight/core/utils/logger.dart';
import 'package:foresight/data/realtime/realtime_service.dart';

import 'fake_app_check_service.dart';
import 'fake_app_lock_service.dart';
import 'fake_biometric_service.dart';
import 'fake_rasp_service.dart';
import 'fake_realtime_service.dart';
import 'fake_screen_protection_service.dart';
import 'fake_secure_storage_service.dart';
import 'fake_session_manager.dart';
import 'unused_api_client.dart';

/// [AppServices] made of fakes. Pass in the ones a test needs to reach.
AppServices fakeAppServices({
  AppLogger? logger,
  SecureStorageService? storage,
  SessionManager? session,
  ApiClient? api,
  ConnectionMonitor? connection,
  AppCheckService? appCheck,
  RaspService? rasp,
  ScreenProtectionService? screenProtection,
  BiometricService? biometrics,
  AppLockService? appLock,
  ThemeService? theme,
  RealtimeService? realtime,
  PushService? push,
  PurchasesService? purchases,
}) => AppServices(
  logger: logger ?? const SilentLogger(),
  storage: storage ?? FakeSecureStorageService(),
  session: session ?? FakeSessionManager(),
  api: api ?? const UnusedApiClient(),
  connection: connection ?? ConnectionMonitor(),
  appCheck: appCheck ?? FakeAppCheckService(),
  rasp: rasp ?? FakeRaspService(),
  screenProtection: screenProtection ?? FakeScreenProtectionService(),
  biometrics: biometrics ?? FakeBiometricService(),
  appLock: appLock ?? FakeAppLockService(),
  theme: theme ?? StoredThemeService(storage: FakeSecureStorageService()),
  realtime: realtime ?? FakeRealtimeService(),
  push: push ?? const UnavailablePushService(),
  purchases: purchases ?? const UnavailablePurchasesService(),
);

/// Returns [services] and records every [Env] it was started with.
class FakeAppStartup implements AppStartup {
  FakeAppStartup([AppServices? services])
    : services = services ?? fakeAppServices();

  final AppServices services;
  final List<Env> envs = <Env>[];

  @override
  Future<AppServices> start(Env env) async {
    envs.add(env);
    return services;
  }
}

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:foresight/app/bindings/data_layer.dart';
import 'package:foresight/app/startup/app_services.dart';
import 'package:foresight/app/startup/push_notifications.dart';
import 'package:foresight/app/startup/session_expiry_listener.dart';
import 'package:foresight/app/startup/session_reminder_service.dart';
import 'package:foresight/core/config/env.dart';
import 'package:foresight/core/config/feature_flags.dart';
import 'package:foresight/core/network/api_client.dart';
import 'package:foresight/core/network/connection_monitor.dart';
import 'package:foresight/core/security/app_check_service.dart';
import 'package:foresight/core/security/app_lock_service.dart';
import 'package:foresight/core/security/biometric_service.dart';
import 'package:foresight/core/security/rasp_service.dart';
import 'package:foresight/core/security/screen_protection_service.dart';
import 'package:foresight/core/security/secure_storage_service.dart';
import 'package:foresight/core/services/analytics_service.dart';
import 'package:foresight/core/services/dialog_service.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/core/services/purchases_service.dart';
import 'package:foresight/core/services/push_service.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:foresight/core/services/theme_service.dart';
import 'package:foresight/core/utils/logger.dart';
import 'package:foresight/data/models/device.dart';
import 'package:foresight/data/realtime/realtime_service.dart';
import 'package:foresight/data/repositories/alerts_repository.dart';
import 'package:foresight/data/repositories/config_repository.dart';
import 'package:foresight/data/repositories/limits_repository.dart';
import 'package:foresight/domain/real_money_gate.dart';
import 'package:foresight/modules/app_lock/app_lock_view_model.dart';
import 'package:foresight/modules/offline/offline_banner_view_model.dart';
import 'package:get/get.dart';

/// App-wide services. Everything here is permanent and registered under its
/// interface type, so tests can swap in a binding that registers fakes.
class InitialBinding extends Bindings {
  InitialBinding(this.env, this.services);

  final Env env;

  /// Built by `AppStartup` before `runApp`.
  final AppServices services;

  @override
  void dependencies() {
    const navigation = GetNavigationService();
    final featureFlags = FeatureFlagService(flavor: env.flavor);
    Get
      ..put<Env>(env, permanent: true)
      ..put<FeatureFlagService>(featureFlags, permanent: true)
      ..put<AppLogger>(services.logger, permanent: true)
      ..put<SecureStorageService>(services.storage, permanent: true)
      // One session under both types: guards read it, repositories sign in.
      ..put<SessionManager>(services.session, permanent: true)
      ..put<SessionService>(services.session, permanent: true)
      ..put<ApiClient>(services.api, permanent: true)
      ..put<ConnectionMonitor>(services.connection, permanent: true)
      ..put<AppCheckService>(services.appCheck, permanent: true)
      ..put<RaspService>(services.rasp, permanent: true)
      ..put<RealMoneyGate>(
        RealMoneyGate(
          flags: featureFlags,
          session: services.session,
          rasp: services.rasp,
        ),
        permanent: true,
      )
      ..put<ScreenProtectionService>(services.screenProtection, permanent: true)
      ..put<BiometricService>(services.biometrics, permanent: true)
      ..put<AppLockService>(services.appLock, permanent: true)
      ..put<ThemeService>(services.theme, permanent: true)
      ..put<RealtimeService>(services.realtime, permanent: true)
      ..put<PushService>(services.push, permanent: true)
      ..put<PurchasesService>(services.purchases, permanent: true)
      ..put<AppLockViewModel>(
        AppLockViewModel(
          lock: services.appLock,
          rasp: services.rasp,
          updateRequired: featureFlags.updateRequired,
        ),
        permanent: true,
      )
      ..put<NavigationService>(navigation, permanent: true)
      ..put<DialogService>(const GetDialogService(), permanent: true)
      ..put<AnalyticsService>(
        DebugAnalyticsService(logger: services.logger),
        permanent: true,
      )
      ..put<SessionExpiryListener>(
        SessionExpiryListener(session: services.session, navigation: navigation)
          ..start(),
        permanent: true,
      );
    DataLayer.register(
      demoEngagement: env.useMockData,
      api: services.api,
      session: services.session,
      featureFlags: featureFlags,
      logger: services.logger,
      permanent: true,
    );
    final reminders = TimedSessionReminderService(
      session: services.session,
      limits: Get.find<LimitsRepository>(),
      dialog: Get.find<DialogService>(),
      navigation: navigation,
      analytics: Get.find<AnalyticsService>(),
    );
    Get
      ..put<OfflineBannerViewModel>(
        OfflineBannerViewModel(
          connection: services.connection,
          config: Get.find<ConfigRepository>(),
        ),
        permanent: true,
      )
      ..put<SessionReminderService>(reminders, permanent: true)
      ..put<DeviceRegistration>(
        DeviceRegistration(
          session: services.session,
          push: services.push,
          alerts: Get.find<AlertsRepository>(),
          platform: defaultTargetPlatform == TargetPlatform.iOS
              ? DevicePlatform.ios
              : DevicePlatform.android,
        )..start(),
        permanent: true,
      )
      ..put<PushOpener>(
        PushOpener(
          push: services.push,
          session: services.session,
          navigation: navigation,
          dialog: Get.find<DialogService>(),
        )..start(),
        permanent: true,
      );
    unawaited(reminders.init());
    // TODO(sprint-3): connectivity and the realtime service.
    // TODO(owner): crash reporting, once a provider is chosen.
  }
}

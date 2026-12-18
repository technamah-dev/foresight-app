import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:foresight/app/startup/firebase_startup.dart';
import 'package:foresight/core/config/env.dart';
import 'package:foresight/core/network/api_client.dart';
import 'package:foresight/core/network/auth_token_api.dart';
import 'package:foresight/core/network/certificate_pinning.dart';
import 'package:foresight/core/network/connection_monitor.dart';
import 'package:foresight/core/network/dio_factory.dart';
import 'package:foresight/core/network/interceptors/log_interceptor.dart';
import 'package:foresight/core/security/app_check_service.dart';
import 'package:foresight/core/security/app_lock_service.dart';
import 'package:foresight/core/security/biometric_service.dart';
import 'package:foresight/core/security/rasp_service.dart';
import 'package:foresight/core/security/screen_protection_service.dart';
import 'package:foresight/core/security/secure_storage_service.dart';
import 'package:foresight/core/services/firebase_push_service.dart';
import 'package:foresight/core/services/purchases_service.dart';
import 'package:foresight/core/services/push_service.dart';
import 'package:foresight/core/services/revenuecat_purchases_service.dart';
import 'package:foresight/core/services/secure_session_service.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:foresight/core/services/theme_service.dart';
import 'package:foresight/core/utils/logger.dart';
import 'package:foresight/data/datasources/mock/fixture_loader.dart';
import 'package:foresight/data/datasources/mock/mock_account_state.dart';
import 'package:foresight/data/datasources/mock/mock_api_interceptor.dart';
import 'package:foresight/data/datasources/mock/mock_market_prices.dart';
import 'package:foresight/data/datasources/mock/mock_practice_state.dart';
import 'package:foresight/data/datasources/mock/mock_purchases_service.dart';
import 'package:foresight/data/datasources/mock/mock_routes.dart';
import 'package:foresight/data/realtime/mock_realtime_service.dart';
import 'package:foresight/data/realtime/realtime_service.dart';
import 'package:foresight/data/realtime/web_socket_realtime_service.dart';

/// The app-wide services, built once before the first frame.
final class AppServices {
  const AppServices({
    required this.logger,
    required this.storage,
    required this.session,
    required this.api,
    required this.connection,
    required this.appCheck,
    required this.rasp,
    required this.screenProtection,
    required this.biometrics,
    required this.appLock,
    required this.theme,
    required this.realtime,
    this.push = const UnavailablePushService(),
    this.purchases = const UnavailablePurchasesService(),
  });

  final AppLogger logger;
  final SecureStorageService storage;
  final SessionManager session;
  final ApiClient api;

  /// Whether [api] last reached the backend; drives the offline banner.
  final ConnectionMonitor connection;
  final AppCheckService appCheck;
  final RaspService rasp;
  final ScreenProtectionService screenProtection;
  final BiometricService biometrics;
  final AppLockService appLock;

  /// The theme picked in Profile, read before the first frame.
  final ThemeService theme;

  /// Live prices: from the fixtures in dev, from the BFF's socket otherwise.
  final RealtimeService realtime;

  /// Firebase Cloud Messaging in staging and prod once Firebase is up;
  /// unavailable in dev, whose mock API pushes nothing (spec §1).
  final PushService push;

  /// The Pro store: the mock store in dev; RevenueCat in an Android build
  /// given its key; otherwise unavailable (spec §1).
  final PurchasesService purchases;
}

abstract interface class AppStartup {
  /// Never throws.
  Future<AppServices> start(Env env);
}

final class DefaultAppStartup implements AppStartup {
  DefaultAppStartup({this._firebase = const FirebaseStartup()});

  final FirebaseStartup _firebase;

  // Every step below is documented never to throw.
  @override
  Future<AppServices> start(Env env) async {
    final logger = RedactingLogger();

    final firebaseReady = await _firebase.initialize(logger: logger);
    final appCheck = firebaseReady && env.appCheck.enabled
        ? FirebaseAppCheckService(logger: logger)
        : const DisabledAppCheckService();
    await appCheck.activate();

    final storage = FlutterSecureStorageService(logger: logger);

    // The same two interceptors end both chains, so token refresh and logout
    // are logged and mocked like every other call.
    final pinner = CertificatePinner(
      env.pinning,
      allowedOrigin: env.apiBaseUrl,
    );
    // Dev only: a mock purchase turns Pro on in the mock API's /me, and the
    // mock API and live prices share each market's price and the practice
    // account (Sprint 21 spec).
    final mockAccount = env.useMockData ? MockAccountState() : null;
    final mockPrices = env.useMockData
        ? MockMarketPrices(FixtureLoader())
        : null;
    final mockPractice = mockPrices == null
        ? null
        : MockPracticeState(fixtures: FixtureLoader(), prices: mockPrices);
    final factory = DioFactory(
      env: env,
      pinner: pinner,
      appCheck: appCheck,
      logger: logger,
      trailingInterceptors: <Interceptor>[
        if (!kReleaseMode) RedactingLogInterceptor(logger: logger),
        if (mockAccount != null)
          MockApiInterceptor(
            fixtures: FixtureLoader(),
            routes: MockRoutes.build(
              account: mockAccount,
              prices: mockPrices,
              practice: mockPractice,
            ),
          ),
      ],
    );

    final session = SecureSessionService(
      storage: storage,
      tokenApi: DioAuthTokenApi(factory.createAuthDio()),
      logger: logger,
    );
    await session.restore();
    if (mockPractice != null) {
      // A new account starts from the fixtures again (spec M4).
      session.events
          .where((event) => event != SessionEvent.signedIn)
          .listen((_) => mockPractice.reset());
    }

    final connection = ConnectionMonitor();
    final api = DioApiClient(
      factory.createApiDio(session),
      connection: connection,
    );

    final rasp = FreeRaspService(
      config: env.rasp,
      reporter: LoggingSecurityEventReporter(logger: logger),
      logger: logger,
    );
    // Never blocks the first frame.
    unawaited(rasp.start());

    final screenProtection = MethodChannelScreenProtectionService(
      logger: logger,
    );
    final biometrics = LocalAuthBiometricService(logger: logger);

    final appLock = DefaultAppLockService(
      session: session,
      biometrics: biometrics,
      storage: storage,
      logger: logger,
      defaultTimeout: env.appLockTimeout,
    );
    await appLock.init();

    final theme = StoredThemeService(storage: storage, logger: logger);
    await theme.init();

    final realtime = env.useMockData
        ? MockRealtimeService(fixtures: FixtureLoader(), prices: mockPrices)
        : (WebSocketRealtimeService(
            url: env.wsUrl,
            connect: ioRealtimeConnector(pinner.createHttpClient),
            tokens: session,
            sessionEvents: session.events,
            appCheck: appCheck,
            logger: logger,
          )..start());

    final purchases = _purchases(env, mockAccount, logger);
    if (purchases is RevenueCatPurchasesService) {
      session.events.listen((_) => purchases.clearSession());
    }
    return AppServices(
      logger: logger,
      storage: storage,
      session: session,
      api: api,
      connection: connection,
      appCheck: appCheck,
      rasp: rasp,
      screenProtection: screenProtection,
      biometrics: biometrics,
      appLock: appLock,
      theme: theme,
      realtime: realtime,
      push: firebaseReady && !env.useMockData
          ? FirebasePushService(logger: logger)
          : const UnavailablePushService(),
      purchases: purchases,
    );
  }

  /// iOS is postponed: it would take its own key.
  static PurchasesService _purchases(
    Env env,
    MockAccountState? mockAccount,
    AppLogger logger,
  ) {
    if (mockAccount != null) return MockPurchasesService(mockAccount);
    final key = env.revenueCatAndroidKey;
    if (key.isEmpty || defaultTargetPlatform != TargetPlatform.android) {
      return const UnavailablePurchasesService();
    }
    return RevenueCatPurchasesService(apiKey: key, logger: logger);
  }
}

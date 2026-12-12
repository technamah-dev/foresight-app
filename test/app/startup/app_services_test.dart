import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/startup/app_services.dart';
import 'package:foresight/app/startup/firebase_startup.dart';
import 'package:foresight/core/config/env.dart';
import 'package:foresight/core/config/flavor.dart';
import 'package:foresight/core/errors/app_exception.dart';
import 'package:foresight/core/network/api_client.dart';
import 'package:foresight/core/network/api_endpoints.dart';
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
import 'package:foresight/core/utils/logger.dart';
import 'package:foresight/data/datasources/mock/mock_purchases_service.dart';
import 'package:foresight/data/realtime/mock_realtime_service.dart';
import 'package:foresight/data/realtime/realtime_service.dart';
import 'package:foresight/data/realtime/web_socket_realtime_service.dart';

const _firebaseDown = FirebaseStartup(platform: TargetPlatform.iOS);

final _firebaseUp = FirebaseStartup(
  initializeApp: () async {},
  platform: TargetPlatform.android,
);

/// Serves `rootBundle` from the project folder, as a dev build bundles
/// `assets/mocks` (plain `flutter test` has no flavoured assets).
void _serveAssetsFromDisk() {
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        ..setMockMessageHandler('flutter/assets', (message) async {
          final file = File(utf8.decode(message!.buffer.asUint8List()));
          if (!file.existsSync()) return null;
          return ByteData.sublistView(file.readAsBytesSync());
        });
  addTearDown(() => messenger.setMockMessageHandler('flutter/assets', null));
}

Object? _fixture(String path) =>
    jsonDecode(File('assets/mocks/$path').readAsStringSync());

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => FlutterSecureStorage.setMockInitialValues(<String, String>{}));

  Future<AppServices> start(
    Env env, {
    FirebaseStartup firebase = _firebaseDown,
  }) async {
    final services = await DefaultAppStartup(firebase: firebase).start(env);
    addTearDown((services.appLock as DefaultAppLockService).dispose);
    addTearDown(switch (services.realtime) {
      final MockRealtimeService mock => mock.dispose,
      final WebSocketRealtimeService socket => socket.dispose,
      _ => () async {},
    });
    return services;
  }

  group('DefaultAppStartup.start', () {
    for (final flavor in Flavor.values) {
      test('${flavor.name}: builds every service; with Firebase down, App '
          'Check is off, RASP not configured, the user signed out and the '
          'app unlocked', () async {
        final env = Env.forFlavor(flavor);

        final services = await start(env);

        expect(services.logger, isA<RedactingLogger>());
        expect(services.storage, isA<FlutterSecureStorageService>());
        expect(services.session, isA<SecureSessionService>());
        expect(services.session.isAuthenticated, isFalse);
        expect(services.api, isA<DioApiClient>());
        expect(services.appCheck, isA<DisabledAppCheckService>());
        expect(services.appCheck.status, AppCheckStatus.disabled);
        expect(services.rasp, isA<FreeRaspService>());
        expect(services.rasp.status, RaspStatus.notConfigured);
        expect(
          services.screenProtection,
          isA<MethodChannelScreenProtectionService>(),
        );
        expect(services.biometrics, isA<LocalAuthBiometricService>());
        expect(services.appLock, isA<DefaultAppLockService>());
        expect(services.appLock.isLocked.value, isFalse);
        expect(services.appLock.timeout, env.appLockTimeout);
        expect(
          services.realtime,
          flavor == Flavor.dev
              ? isA<MockRealtimeService>()
              : isA<WebSocketRealtimeService>(),
        );
        expect(services.realtime.status, RealtimeStatus.offline);
        expect(
          services.purchases,
          flavor == Flavor.dev
              ? isA<MockPurchasesService>()
              : isA<UnavailablePurchasesService>(),
        );
        expect(services.push, isA<UnavailablePushService>());
      });
    }

    test('with Firebase up, staging and prod push through Firebase; dev, '
        'whose mock API pushes nothing, does not', () async {
      final pushes = <Flavor, PushService>{
        for (final flavor in Flavor.values)
          flavor: (await start(
            Env.forFlavor(flavor),
            firebase: _firebaseUp,
          )).push,
      };

      expect(pushes[Flavor.dev], isA<UnavailablePushService>());
      expect(pushes[Flavor.staging], isA<FirebasePushService>());
      expect(pushes[Flavor.prod], isA<FirebasePushService>());
    });

    test("an Android build given RevenueCat's key sells Pro through "
        'RevenueCat; dev keeps the mock store, and iOS has none', () async {
      Env withKey(Flavor flavor) {
        final env = Env.forFlavor(flavor);
        return Env(
          flavor: env.flavor,
          apiBaseUrl: env.apiBaseUrl,
          wsUrl: env.wsUrl,
          useMockData: env.useMockData,
          pinning: env.pinning,
          appCheck: env.appCheck,
          rasp: env.rasp,
          appLockTimeout: env.appLockTimeout,
          revenueCatAndroidKey: 'goog_sample_public_key',
        );
      }

      final staging = await start(withKey(Flavor.staging));
      final prod = await start(withKey(Flavor.prod));
      final dev = await start(withKey(Flavor.dev));
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final ios = await start(withKey(Flavor.prod));

      expect(staging.purchases, isA<RevenueCatPurchasesService>());
      expect(prod.purchases, isA<RevenueCatPurchasesService>());
      expect(dev.purchases, isA<MockPurchasesService>());
      expect(ios.purchases, isA<UnavailablePurchasesService>());
    });

    test('with Firebase up, App Check goes through Firebase and a failed '
        'activation does not stop the app', () async {
      final services = await start(
        Env.forFlavor(Flavor.staging),
        firebase: _firebaseUp,
      );

      expect(services.appCheck, isA<FirebaseAppCheckService>());
      // No Firebase app exists under flutter test.
      expect(services.appCheck.status, AppCheckStatus.failed);
      expect(await services.appCheck.getToken(), isNull);
    });

    test(
      'App Check switched off for a flavour stays off with Firebase up',
      () async {
        final staging = Env.forFlavor(Flavor.staging);
        final env = Env(
          flavor: staging.flavor,
          apiBaseUrl: staging.apiBaseUrl,
          wsUrl: staging.wsUrl,
          useMockData: staging.useMockData,
          pinning: staging.pinning,
          appCheck: const AppCheckConfig(enabled: false),
          rasp: staging.rasp,
          appLockTimeout: staging.appLockTimeout,
          revenueCatAndroidKey: staging.revenueCatAndroidKey,
        );

        final services = await start(env, firebase: _firebaseUp);

        expect(services.appCheck, isA<DisabledAppCheckService>());
      },
    );

    test('restores a stored session before the app starts', () async {
      FlutterSecureStorage.setMockInitialValues(<String, String>{
        SecureKey.refreshToken.storageKey: 'stored-refresh-token',
        SecureKey.accessToken.storageKey: 'stored-access-token',
        SecureKey.accessTokenExpiresAt.storageKey: DateTime.now()
            .toUtc()
            .add(const Duration(minutes: 10))
            .toIso8601String(),
      });

      final services = await start(Env.forFlavor(Flavor.staging));

      expect(services.session.isAuthenticated, isTrue);
      expect(services.session.accessToken, 'stored-access-token');
    });

    test('dev answers from the fixtures on both chains: an expired session '
        'refreshes and the call goes through, all without a network', () async {
      _serveAssetsFromDisk();
      FlutterSecureStorage.setMockInitialValues(<String, String>{
        SecureKey.refreshToken.storageKey: 'mock-refresh-token-1',
        SecureKey.accessToken.storageKey: 'mock-access-token-1',
        SecureKey.accessTokenExpiresAt.storageKey: '2026-01-01T00:00:00.000Z',
      });
      final services = await start(Env.forFlavor(Flavor.dev));

      final me = await services.api.get(ApiEndpoints.me);
      final config = await services.api.get(
        ApiEndpoints.config,
        authenticated: false,
      );

      expect(me, _fixture('account/me.json'));
      expect(config, _fixture('config/config.json'));
      // Only the auth chain's mock could have answered /auth/refresh.
      expect(services.session.accessToken, 'mock-access-token-2');

      // A mock purchase turns Pro on in the mock API's /me.
      final offer = await services.purchases.packages();
      await services.purchases.buy(offer.first);
      final afterPurchase = await services.api.get(ApiEndpoints.me);
      expect(afterPurchase, <String, Object?>{
        ...?(me as Map<String, Object?>?),
        'isPro': true,
      });
    });

    for (final flavor in <Flavor>[Flavor.staging, Flavor.prod]) {
      test('${flavor.name} never answers from the fixtures', () async {
        _serveAssetsFromDisk();
        final services = await start(Env.forFlavor(flavor));

        // flutter_test answers every real HTTP request with a 400.
        await expectLater(
          services.api.get(ApiEndpoints.config, authenticated: false),
          throwsA(isA<AppException>()),
        );
      });
    }
  });
}

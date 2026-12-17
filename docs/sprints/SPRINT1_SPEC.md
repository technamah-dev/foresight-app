# Sprint 1 spec: core and security (binding contract)

Project: Foresight, `/Users/dhruvin/TechNamah/Technamah_Products/PolyMarket`, branch
`sprint-1-core-security`. Flutter 3.47.5, Dart 3.13.4. Written by the planner on 2026-12-11 after
probing every package in a throwaway copy (`/private/tmp/claude-501/s/742737326353/scratchpad/s1_probe`).

This file is the contract between four agents: **network**, **device**, **data** (the three
builders) and **integrator**. If something here is wrong, stop and report it to the orchestrator;
do not silently change a published signature.

## 0. Ground rules for every agent

- No git commits, pushes, branch changes, stash or clean. No `flutter upgrade`. No downloads other
  than pub packages through `flutter pub` (Gradle and Swift Package Manager fetching the native
  SDKs of those packages during a build is expected and allowed).
- **Only the integrator edits `pubspec.yaml` / `pubspec.lock`, translations, Gradle files, `README.md`,
  `lib/app/**` (except the files assigned to device below) and `test/helpers/test_initial_binding.dart`.**
- Edit only files you own (section 2). You may create new private test helpers inside your own
  test files. Never import another owner's `test/helpers/fake_*.dart` while they may still be
  writing it: for other owners' interfaces, use `mocktail` mocks or a tiny private fake inside
  your own test file.
- MVVM/GetX rules from build spec section 5: no `Get.put`/`Get.find` in widgets (a `GetView`'s
  `controller` and a `GetMiddleware` resolving a service are fine), no `BuildContext` in
  ViewModels, services behind `abstract interface class` types, constructor injection everywhere.
- Every user-visible string goes through `'key'.tr`. The keys for this sprint are fixed in
  section 6; the integrator adds them in Phase 0, so you can reference them immediately.
- Never log tokens, OTPs, emails, phone numbers, ids, location. Never put a token in a URL.
- No invented legal text, prices, fees, hosts, certificate pins or partner details. Use
  `[TODO: ...]` placeholders and TODO comments of the form `// TODO(sprint-N): ...` or
  `// TODO(backend): ...`.
- Play money only. The server decides balances, eligibility and every flag.
- `very_good_analysis` is strict (info-level lints fail `flutter analyze`). Format with
  `dart format`. Page width 80, trailing commas automated.
- Tests for everything you add. Tests must pass under plain `flutter test` (no `--flavor`, no
  plugins, `defaultTargetPlatform == android`).

## 1. Phases (the orchestrator must sequence these)

| Phase | Who | What | Done when |
| --- | --- | --- | --- |
| 0 | integrator, alone | pubspec dependencies and flavoured asset entries (create the empty asset folders with a `.gitkeep`), Gradle plugin, translations keys (section 6), the **contract files** of section 3 copied byte for byte | `flutter pub get`, `dart format --set-exit-if-changed lib test`, `flutter analyze` and `flutter test` all exit 0 |
| 1 | network, device, data in parallel | everything they own (section 2) | each owner: `dart format --output=none --set-exit-if-changed <own files>` exit 0, `flutter analyze` reports no issue in own files, `flutter test <own test files>` exit 0 |
| 2 | integrator | Env fields, startup and bootstrap, InitialBinding, app shell overlays, route middleware, TestInitialBinding, README, full gate | `tool/check.sh` (full, not `--quick`) exits 0 |

After Phase 0 each contract file belongs to the owner listed in section 2. Owners may add
implementation classes to their contract files, but must not change, rename or remove anything
in section 3.

## 1a. Package decisions (verified on this SDK)

All resolved with `flutter pub add` in the probe copy; `flutter pub outdated --no-transitive`
reports every direct dependency up to date (only `very_good_analysis` 11.1.0 exists but does not
resolve; leave it).

| Package | Constraint | Locked | Why |
| --- | --- | --- | --- |
| `dio` | `^5.11.1` | 5.11.1 | HTTP client, interceptors, `IOHttpClientAdapter(createHttpClient:)` for pinning |
| `flutter_secure_storage` | `^11.2.0` | 11.2.0 | tokens in Keychain / Keystore-backed storage |
| `firebase_core` | `^5.2.0` | 5.2.0 | needed by App Check |
| `firebase_app_check` | `^0.5.2` | 0.5.2 | Play Integrity (release) / debug provider (debug) |
| `local_auth` | `^3.0.3` | 3.0.3 (android 2.3.2, darwin 2.1.0) | biometric or passcode lock |
| `freerasp` | `^9.1.0` | 9.1.0 | RASP (root/jailbreak, debugger, emulator, hooks, tamper). The spec's suggestion; builds on AGP 9.1 |
| `crypto` | `^3.0.8` | 3.0.8 | SHA-256 of the certificate's public key for pins (was transitive; now direct) |
| `uuid` | `^4.7.0` | 4.7.0 | `X-Request-Id`, later idempotency keys |
| dev: `fake_async` | `^1.3.3` | 1.3.3 | timers in retry, App Check timeout and app lock tests |

Exact Phase 0 commands (integrator, in the real project):

```sh
flutter pub add dio:^5.11.1 flutter_secure_storage:^11.2.0 firebase_core:^5.2.0 \
  firebase_app_check:^0.5.2 local_auth:^3.0.3 freerasp:^9.1.0 crypto:^3.0.8 uuid:^4.7.0
flutter pub add dev:fake_async:^1.3.3
```

Deliberately **not** added:

- A logger package: a ~60-line `RedactingLogger` over `dart:developer` is enough and keeps
  redaction in one place.
- A screenshot-protection package: FLAG_SECURE via an 18-line method channel in `MainActivity`
  (verified to build); the iOS app-switcher cover is a pure Flutter widget.
- A pinning package: pinning is done in Dart with `HttpClient.connectionFactory`, verified in the
  probe (section 4.1.3).
- `freezed` / `json_serializable` / `build_runner`: Sprint 1 has no domain models. They arrive
  with the first repository that needs them (Sprint 2 or 3).

### Gradle, Android and iOS consequences (all verified by real builds in the probe)

- `minSdk` stays **24** (from the Flutter Gradle plugin). Highest plugin requirement: 24
  (`local_auth_android`, `flutter_secure_storage`); `freerasp` needs 23.
- Google Services Gradle plugin **4.4.4** works with AGP 9.1.0 / Gradle 9.3.1:
  - `android/settings.gradle.kts`, inside `plugins { }` after the Kotlin line:
    `id("com.google.gms.google-services") version "4.4.4" apply false`
  - `android/app/build.gradle.kts`, inside `plugins { }` right after `id("com.android.application")`:
    `id("com.google.gms.google-services")`
  - The per-flavour files `android/app/src/{dev,staging,prod}/google-services.json` are picked up
    automatically; `processDevDebugGoogleServices`, `processStagingDebugGoogleServices`,
    `processProdDebugGoogleServices`, `processProdReleaseGoogleServices` all succeed and resolve
    project ids `foresight-tn-dev`, `foresight-tn-staging`, `foresight-tn-prod`.
- `local_auth` needs `MainActivity : FlutterFragmentActivity()` and an AppCompat theme parent for
  `LaunchTheme` and `NormalTheme` (crash on Android 8 and below otherwise). `Theme.AppCompat.*`
  resolves without adding a Gradle dependency (AppCompat arrives transitively). Verified.
- `freerasp` adds Talsec's own Maven repositories (`europe-west3-maven.pkg.dev/talsec-artifact-repository/...`)
  from inside its plugin `build.gradle`; Gradle downloads its closed-source binaries from there.
  It also applies the Kotlin Gradle Plugin, so every Android build prints: "Your app uses the
  following plugins that apply Kotlin Gradle Plugin (KGP): freerasp. Future versions of Flutter will
  fail to build...". The build succeeds today. Track it (risk R1).
- Merged Android manifest gains `USE_BIOMETRIC`, `USE_FINGERPRINT`, `ACCESS_NETWORK_STATE`,
  `ACCESS_WIFI_STATE`, `RECEIVE_BOOT_COMPLETED` (freeRASP's time check) and `READ_GSERVICES`.
  Record them for the Play "Data safety" form (Sprint 7).
- iOS builds through **Swift Package Manager** (there is no Podfile). The first iOS build fetches
  the Firebase iOS SDK from GitHub and writes two new lock files that must be kept with the change:
  `ios/Runner.xcworkspace/xcshareddata/swiftpm/Package.resolved` and
  `ios/Runner.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved`.
  `flutter build ios --simulator --debug --flavor dev -t lib/main_dev.dart` succeeds and
  `/usr/bin/ruby tool/ios_flavors.rb --check` still passes afterwards.
- iOS runtime: there is no `GoogleService-Info.plist`, so `Firebase.initializeApp()` must never be
  called on iOS (it would throw). App Check is `disabled` there, RASP is `notConfigured` (no Team
  ID), FLAG_SECURE is a no-op, and the privacy cover handles the app switcher.
  `local_auth` needs `NSFaceIDUsageDescription` in `ios/Runner/Info.plist` (integrator adds it).
- Flavoured assets work: an asset entry with `flavors: [dev]` is bundled in the dev APK and absent
  from the staging APK (verified by inspecting both APKs). **But plain `flutter test` (no
  `--flavor`) does not see flavoured assets** (verified: `rootBundle.loadString` fails without
  `--flavor dev`). Therefore no test may load fixtures through `rootBundle`; tests use
  `DiskAssetBundle` (section 4.3).
- Pinning on macOS test hosts: Apple's trust evaluation rejects a TLS leaf valid for more than
  398 days, so the TLS test fixtures are long-lived self-signed certificates and the tests pass a
  test-only `onBadCertificate: (_) => true` to skip CA validation. The pin check is independent
  of CA validation and still runs (verified).

## 2. Files and owners

Every path is relative to the project root. "C" marks a contract file (section 3) that the
integrator creates verbatim in Phase 0; ownership then passes to the listed owner. Every file has
exactly one owner.

### network

| Path | Kind | Content |
| --- | --- | --- |
| `lib/core/errors/app_exception.dart` | C | sealed `AppException` hierarchy |
| `lib/core/errors/error_mapper.dart` | new | `ErrorMapper` (DioException to AppException, AppException to AppFailure, `guard`) |
| `lib/core/network/api_client.dart` | C | `ApiClient`, `ApiHeaders`, `ApiExtras`; add `DioApiClient` here |
| `lib/core/network/api_endpoints.dart` | new | path constants from build spec section 7 |
| `lib/core/network/certificate_pinning.dart` | new | `PinningConfig`, `CertificatePinner` |
| `lib/core/network/dio_factory.dart` | new | `DioFactory`, `RetryPolicy` |
| `lib/core/network/auth_token_api.dart` | new | `DioAuthTokenApi implements AuthTokenApi` |
| `lib/core/network/interceptors/request_id_interceptor.dart` | new | `RequestIdInterceptor` |
| `lib/core/network/interceptors/app_check_interceptor.dart` | new | `AppCheckInterceptor` |
| `lib/core/network/interceptors/auth_interceptor.dart` | new | `AuthInterceptor` |
| `lib/core/network/interceptors/retry_interceptor.dart` | new | `RetryInterceptor` |
| `lib/core/security/secure_storage_service.dart` | C | `SecureKey`, `SecureStorageService`; add `FlutterSecureStorageService` here |
| `lib/core/services/session_service.dart` | C (replaces the Sprint 0 file) | `SessionService`, `SignedOutSessionService`, `AuthTokens`, `TokenProvider`, `SessionEvent`, `SessionManager`, `AuthTokenApi` |
| `lib/core/services/secure_session_service.dart` | new | `SecureSessionService implements SessionManager` |
| `test/core/errors/app_exception_test.dart` | new | |
| `test/core/errors/error_mapper_test.dart` | new | |
| `test/core/network/api_client_test.dart` | new | |
| `test/core/network/api_endpoints_test.dart` | new | |
| `test/core/network/certificate_pinning_test.dart` | new | includes the non-matching-certificate rejection test |
| `test/core/network/dio_factory_test.dart` | new | |
| `test/core/network/auth_token_api_test.dart` | new | |
| `test/core/network/interceptors/request_id_interceptor_test.dart` | new | |
| `test/core/network/interceptors/app_check_interceptor_test.dart` | new | |
| `test/core/network/interceptors/auth_interceptor_test.dart` | new | |
| `test/core/network/interceptors/retry_interceptor_test.dart` | new | |
| `test/core/security/secure_storage_service_test.dart` | new | |
| `test/core/services/session_service_test.dart` | change | keep the Sprint 0 tests, add `AuthTokens` tests |
| `test/core/services/secure_session_service_test.dart` | new | |
| `test/helpers/tls_fixtures.dart` | new | PEM cert/key pairs + their pins as Dart constants |
| `test/helpers/fake_secure_storage_service.dart` | new | in-memory `FakeSecureStorageService` |
| `test/helpers/fake_session_manager.dart` | new | `FakeSessionManager extends FakeSessionService implements SessionManager` |

### device

| Path | Kind | Content |
| --- | --- | --- |
| `lib/core/security/app_check_service.dart` | C | `AppCheckStatus`, `AppCheckService`; add `AppCheckConfig`, `AppCheckGateway`, `FirebaseAppCheckGateway`, `FirebaseAppCheckService`, `DisabledAppCheckService` |
| `lib/core/security/rasp_service.dart` | C | `SecuritySignal`, `compromisingSignals`, `RaspStatus`, `RaspService`, `SecurityEventReporter`; add `RaspConfig`, `TalsecGateway`, `FreeRaspTalsecGateway`, `FreeRaspService`, `NoopRaspService`, `LoggingSecurityEventReporter` |
| `lib/core/security/screen_protection_service.dart` | C | `ScreenProtectionService`; add `MethodChannelScreenProtectionService` |
| `lib/core/security/screen_protected.dart` | new | `ScreenProtected` widget (acquire on mount, release on dispose) |
| `lib/core/security/biometric_service.dart` | C | `BiometricReason`, `BiometricResult`, `BiometricService`; add `LocalAuthBiometricService` |
| `lib/core/security/app_lock_service.dart` | C | `AppLockService`; add `DefaultAppLockService` (build spec section 5 calls this file `session_timeout_service.dart`; the name changes because it is an app lock, not a session timeout) |
| `lib/core/security/privacy_cover.dart` | new | `PrivacyCover` widget (iOS app-switcher overlay) |
| `lib/app/middlewares/screen_protection_middleware.dart` | new | `ScreenProtectionMiddleware` |
| `lib/modules/app_lock/app_lock_view_model.dart` | new | `AppLockViewModel` |
| `lib/modules/app_lock/app_lock_view.dart` | new | `AppLockView` (overlay over the whole app) |
| `android/app/src/main/kotlin/com/technamah/foresight/MainActivity.kt` | change | `FlutterFragmentActivity` + `foresight/screen_protection` channel |
| `android/app/src/main/res/values/styles.xml` | change | both parents `Theme.AppCompat.Light.NoActionBar` |
| `android/app/src/main/res/values-night/styles.xml` | change | both parents `Theme.AppCompat.NoActionBar` |
| `test/core/security/app_check_service_test.dart` | new | |
| `test/core/security/rasp_service_test.dart` | new | |
| `test/core/security/screen_protection_service_test.dart` | new | |
| `test/core/security/screen_protected_test.dart` | new | |
| `test/core/security/biometric_service_test.dart` | new | |
| `test/core/security/app_lock_service_test.dart` | new | |
| `test/core/security/privacy_cover_test.dart` | new | |
| `test/app/middlewares/screen_protection_middleware_test.dart` | new | |
| `test/modules/app_lock/app_lock_view_model_test.dart` | new | |
| `test/modules/app_lock/app_lock_view_test.dart` | new | |
| `test/helpers/fake_app_check_service.dart` | new | |
| `test/helpers/fake_rasp_service.dart` | new | |
| `test/helpers/fake_screen_protection_service.dart` | new | |
| `test/helpers/fake_biometric_service.dart` | new | |
| `test/helpers/fake_app_lock_service.dart` | new | |

### data

| Path | Kind | Content |
| --- | --- | --- |
| `lib/core/utils/logger.dart` | C | `LogLevel`, `AppLogger`, `SilentLogger`; add `LogSink`, `RedactingLogger` |
| `lib/core/security/redactor.dart` | new | `Redactor` |
| `lib/core/network/interceptors/log_interceptor.dart` | new | `RedactingLogInterceptor` (debug builds only) |
| `lib/data/datasources/mock/fixture_loader.dart` | new | `FixtureLoader` |
| `lib/data/datasources/mock/mock_routes.dart` | new | `MockRoute`, `MockRoutes.all` |
| `lib/data/datasources/mock/mock_api_interceptor.dart` | new | `MockApiInterceptor` |
| `assets/mocks/auth/otp_request.json` | new | |
| `assets/mocks/auth/otp_verify.json` | new | |
| `assets/mocks/auth/refresh.json` | new | |
| `assets/mocks/account/me.json` | new | |
| `assets/mocks/config/config.json` | new | |
| `assets/mocks/eligibility/check.json` | new | |
| `assets/mocks/markets/list.json` | new | page 1 |
| `assets/mocks/markets/list_page_2.json` | new | page 2 (last) |
| `assets/mocks/markets/orderbook.json` | new | generic; ticker filled in by the interceptor |
| `assets/mocks/markets/candles.json` | new | generic; ticker and range filled in by the interceptor |
| `assets/mocks/markets/detail/SAMPLE-CPI-27JAN.json` | new | Economy |
| `assets/mocks/markets/detail/SAMPLE-BTC-27JAN-100K.json` | new | Crypto |
| `assets/mocks/markets/detail/SAMPLE-FILM-27-BESTPIC.json` | new | Culture |
| `assets/mocks/markets/detail/SAMPLE-NYC-SNOW-27JAN.json` | new | Weather |
| `assets/mocks/practice/portfolio.json` | new | |
| `assets/mocks/practice/position.json` | new | generic; ticker filled in by the interceptor |
| `assets/mocks/practice/order_filled.json` | new | response to POST /practice/orders |
| `assets/mocks/practice/position_closed.json` | new | response to POST /practice/positions/{ticker}/close |
| `assets/mocks/practice/activity.json` | new | |
| `test/core/security/redactor_test.dart` | new | |
| `test/core/utils/logger_test.dart` | new | |
| `test/core/network/interceptors/log_interceptor_test.dart` | new | |
| `test/data/datasources/mock/fixture_loader_test.dart` | new | |
| `test/data/datasources/mock/mock_routes_test.dart` | new | |
| `test/data/datasources/mock/mock_api_interceptor_test.dart` | new | |
| `test/data/datasources/mock/fixtures_contract_test.dart` | new | |
| `test/helpers/disk_asset_bundle.dart` | new | `AssetBundle` reading from the project folder |
| `test/helpers/recording_logger.dart` | new | `RecordingLogger implements AppLogger` |

### integrator

| Path | Kind | Content |
| --- | --- | --- |
| `pubspec.yaml`, `pubspec.lock` | change | Phase 0 deps (section 1a) and assets (section 4.4.1) |
| `assets/mocks/**/.gitkeep` | new (Phase 0) | so the asset folders exist before data fills them; delete each `.gitkeep` in Phase 2 once the folder has a JSON file |
| `android/settings.gradle.kts` | change | Google Services plugin 4.4.4 `apply false` |
| `android/app/build.gradle.kts` | change | apply `com.google.gms.google-services` |
| `ios/Runner/Info.plist` | change | `NSFaceIDUsageDescription` |
| `ios/Runner.xcworkspace/xcshareddata/swiftpm/Package.resolved`, `ios/Runner.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved` | generated | produced by the iOS build in the gate; keep them |
| the 10 contract files of section 3 | Phase 0 only | copy verbatim, then hand over |
| `lib/core/config/env.dart` | change | new fields (section 4.4.2) |
| `lib/app/startup/firebase_startup.dart` | new | `FirebaseStartup` (Android only) |
| `lib/app/startup/app_services.dart` | new | `AppServices` + `AppStartup` / `DefaultAppStartup` (builds every service in order) |
| `lib/app/startup/session_expiry_listener.dart` | new | sends the user to Welcome on `SessionEvent.expired` |
| `lib/app/bootstrap.dart` | change | async startup before `runApp`, injectable for tests |
| `lib/app/bindings/initial_binding.dart` | change | registers `AppServices` |
| `lib/app/app.dart` | change | `builder:` with `PrivacyCover` and `AppLockView` |
| `lib/app/routes/app_pages.dart` | change | `ScreenProtectionMiddleware` on trade sheet, profile, account deletion |
| `lib/app/translations/en_us.dart` | change (Phase 0) | keys of section 6 |
| `README.md` | change | Sprint 1 status, Firebase, App Check, RASP, pinning rotation plan, mocks |
| `test/core/config/env_test.dart` | change | |
| `test/app/startup/firebase_startup_test.dart` | new | |
| `test/app/startup/app_services_test.dart` | new | |
| `test/app/startup/session_expiry_listener_test.dart` | new | |
| `test/app/bootstrap_test.dart` | change | |
| `test/app/bindings/initial_binding_test.dart` | change | |
| `test/app/app_test.dart` | change | overlays |
| `test/app/routes/app_pages_test.dart` | change | middleware placement |
| `test/app/translations/en_us_test.dart` | change | new keys present, `BiometricReason` keys exist |
| `test/helpers/test_initial_binding.dart`, `test/helpers/helpers_test.dart` | change | register the new fakes |

Not touched by anyone: `tool/check.sh`, `analysis_options.yaml`, `tool/ios_flavors.rb`,
`android/app/src/main/AndroidManifest.xml` (already `allowBackup="false"` and
`usesCleartextTraffic="false"`), the `google-services.json` files (already in place, client
config, fine to keep in the repository; never add a service-account key).

## 3. Contract files (copy verbatim in Phase 0)
These ten files compile together on this SDK with zero analyzer issues and leave all 236 Sprint 0 tests green (verified in the probe). Copy each block byte for byte. `session_service.dart` replaces the Sprint 0 file; `FakeSessionService` still implements `SessionService` unchanged.

### 3.1 `lib/core/errors/app_exception.dart` (owner: network)

```dart
/// Typed exceptions thrown by the API client and data sources.
///
/// Repositories turn them into an `AppFailure` with `ErrorMapper`; they never
/// reach a ViewModel. None of them carries raw server text, tokens or
/// personal data, so they are safe to log.
sealed class AppException implements Exception {
  const AppException();
}

/// No connection, DNS failure, connection reset.
final class NetworkException extends AppException {
  const NetworkException();
}

/// Connect, send or receive timeout.
final class RequestTimeoutException extends AppException {
  const RequestTimeoutException();
}

/// The server's certificate did not match a configured pin.
final class CertificatePinningException extends AppException {
  const CertificatePinningException();
}

/// HTTP 401, or the refresh token was rejected.
final class UnauthorizedException extends AppException {
  const UnauthorizedException();
}

/// HTTP 403 with error code `region_not_allowed`.
final class ForbiddenRegionException extends AppException {
  const ForbiddenRegionException();
}

/// HTTP 403 with error code `integrity_check_failed` (App Check or device).
final class IntegrityException extends AppException {
  const IntegrityException();
}

/// HTTP 429. [retryAfter] comes from the Retry-After header when present.
final class RateLimitedException extends AppException {
  const RateLimitedException({this.retryAfter});

  final Duration? retryAfter;
}

/// HTTP 400 or 422. [fields] holds the names the server rejected, never the
/// values.
final class ValidationException extends AppException {
  const ValidationException({this.fields = const <String>{}});

  final Set<String> fields;
}

/// HTTP 5xx, or another 4xx the app has no specific case for.
final class ServerException extends AppException {
  const ServerException({required this.statusCode});

  final int statusCode;
}

/// Anything else, including an unreadable response body.
final class UnknownException extends AppException {
  const UnknownException();
}
```

### 3.2 `lib/core/utils/logger.dart` (owner: data)

```dart
/// Log levels. Release builds keep [warning] and [error] only.
enum LogLevel { debug, info, warning, error }

/// The app's single logger. Implementations redact tokens, OTPs, emails,
/// phone numbers, ids and location before anything is written, but callers
/// still never pass personal data or tokens on purpose.
abstract interface class AppLogger {
  void debug(String message);

  void info(String message);

  void warning(String message, {Object? error, StackTrace? stackTrace});

  void error(String message, {Object? error, StackTrace? stackTrace});
}

/// Writes nothing. For tests and for code that runs before the logger exists.
final class SilentLogger implements AppLogger {
  const SilentLogger();

  @override
  void debug(String message) {}

  @override
  void info(String message) {}

  @override
  void warning(String message, {Object? error, StackTrace? stackTrace}) {}

  @override
  void error(String message, {Object? error, StackTrace? stackTrace}) {}
}
```

### 3.3 `lib/core/security/secure_storage_service.dart` (owner: network)

```dart
/// Every value the app keeps in secure storage. Nothing else may be stored
/// there, and tokens may be stored nowhere else.
enum SecureKey {
  accessToken('auth.access_token'),
  refreshToken('auth.refresh_token'),

  /// ISO-8601 UTC timestamp.
  accessTokenExpiresAt('auth.access_token_expires_at'),

  /// 'true' or 'false'. Missing means enabled.
  appLockEnabled('settings.app_lock_enabled'),

  /// Whole seconds. Missing means the default (5 minutes).
  appLockTimeoutSeconds('settings.app_lock_timeout_seconds');

  SecureKey(this.storageKey);

  final String storageKey;
}

/// Keychain (iOS, `first_unlock_this_device`) and Keystore-backed (Android)
/// storage.
abstract interface class SecureStorageService {
  /// Null when missing or unreadable. Never throws.
  Future<String?> read(SecureKey key);

  /// Throws `UnknownException` when the platform store fails.
  Future<void> write(SecureKey key, String value);

  /// Throws `UnknownException` when the platform store fails.
  Future<void> delete(SecureKey key);

  /// Deletes every [SecureKey]. Used on sign-out and account deletion.
  /// Never throws; failures are logged.
  Future<void> wipe();
}
```

### 3.4 `lib/core/network/api_client.dart` (owner: network)

```dart
/// The only way feature code talks to our backend (never to a partner).
///
/// Paths start with '/' and are relative to `Env.apiBaseUrl` (which ends in
/// /v1); use the constants in `ApiEndpoints`. Every method returns the decoded
/// JSON body (a Map, a List or null for an empty body) and throws only an
/// `AppException`.
abstract interface class ApiClient {
  Future<Object?> get(
    String path, {
    Map<String, Object?> query = const <String, Object?>{},
    bool authenticated = true,
  });

  /// Pass [idempotencyKey] (UUID v4) for every state-changing intent such as
  /// a practice order; it is sent as the Idempotency-Key header and makes the
  /// request safe to retry.
  Future<Object?> post(
    String path, {
    Object? body,
    String? idempotencyKey,
    bool authenticated = true,
  });

  Future<Object?> put(String path, {Object? body, bool authenticated = true});

  Future<Object?> patch(String path, {Object? body, bool authenticated = true});

  Future<Object?> delete(
    String path, {
    Object? body,
    bool authenticated = true,
  });
}

/// Header names shared by the interceptors.
abstract final class ApiHeaders {
  static const authorization = 'Authorization';
  static const requestId = 'X-Request-Id';
  static const idempotencyKey = 'Idempotency-Key';
  static const appCheck = 'X-Firebase-AppCheck';
  static const retryAfter = 'Retry-After';
}

/// Keys in Dio's `RequestOptions.extra` shared by the interceptors.
abstract final class ApiExtras {
  /// true: send without the access token (token endpoints, public config).
  static const skipAuth = 'foresight.skip_auth';

  /// Set by the auth interceptor on its single retry after a refresh.
  static const authRetried = 'foresight.auth_retried';

  /// Number of retries the retry interceptor has made so far.
  static const retryAttempt = 'foresight.retry_attempt';
}
```

### 3.5 `lib/core/services/session_service.dart` (owner: network)

```dart
/// What the route middlewares need to know about the current user.
/// The server decides every value; the app only mirrors its last answer.
abstract interface class SessionService {
  bool get isAuthenticated;

  /// Age and risk disclosures accepted for the current legal version.
  bool get hasAcceptedCurrentDisclosures;

  /// Server-side eligibility for real-money trading. False until the server
  /// says otherwise.
  bool get isRealMoneyEligible;

  bool get isPro;
}

/// Nobody is signed in. Used by tests and as a safe fallback.
final class SignedOutSessionService implements SessionService {
  const SignedOutSessionService();

  @override
  bool get isAuthenticated => false;

  @override
  bool get hasAcceptedCurrentDisclosures => false;

  @override
  bool get isRealMoneyEligible => false;

  @override
  bool get isPro => false;
}

/// Tokens returned by POST /auth/otp/verify, /auth/social and /auth/refresh:
/// `{"accessToken": "...", "refreshToken": "...", "expiresIn": 900}`.
/// [toString] never prints a token.
final class AuthTokens {
  const AuthTokens({
    required this.accessToken,
    required this.refreshToken,
    required this.accessTokenExpiresAt,
  });

  /// Throws [FormatException] when a field is missing or has the wrong type.
  factory AuthTokens.fromJson(
    Map<String, Object?> json, {
    required DateTime receivedAt,
  }) {
    final access = json['accessToken'];
    final refresh = json['refreshToken'];
    final expiresIn = json['expiresIn'];
    if (access is! String || access.isEmpty) {
      throw const FormatException('accessToken');
    }
    if (refresh is! String || refresh.isEmpty) {
      throw const FormatException('refreshToken');
    }
    if (expiresIn is! int || expiresIn <= 0) {
      throw const FormatException('expiresIn');
    }
    return AuthTokens(
      accessToken: access,
      refreshToken: refresh,
      accessTokenExpiresAt: receivedAt.toUtc().add(
        Duration(seconds: expiresIn),
      ),
    );
  }

  final String accessToken;

  /// Single use: the server rotates it on every refresh.
  final String refreshToken;

  /// UTC.
  final DateTime accessTokenExpiresAt;

  @override
  String toString() => 'AuthTokens(<redacted>)';
}

/// What the API client's auth interceptor needs from the session.
abstract interface class TokenProvider {
  /// The current access token, or null when signed out. Never log it.
  String? get accessToken;

  /// True when signed in and the access token is missing or expires within
  /// [leeway].
  bool accessTokenExpiresWithin(Duration leeway);

  /// Exchanges the refresh token for new tokens. Single-flight: concurrent
  /// callers share one POST /auth/refresh. Returns true when a new access
  /// token is available. When the server rejects the refresh token (401 or
  /// 403), the session is wiped, [SessionEvent.expired] is emitted and it
  /// returns false. Never throws.
  Future<bool> refreshTokens();
}

enum SessionEvent { signedIn, signedOut, expired }

/// The real session: tokens in secure storage, server-decided flags in memory.
abstract interface class SessionManager
    implements SessionService, TokenProvider {
  /// Loads tokens from secure storage. Call once at startup, before runApp.
  /// Never throws; unreadable storage means signed out.
  Future<void> restore();

  /// Persists tokens after sign-in (Sprint 2) and emits
  /// [SessionEvent.signedIn].
  Future<void> signIn(AuthTokens tokens);

  /// Calls POST /auth/logout (or /auth/logout-all) best-effort, then always
  /// wipes secure storage and in-memory state and emits
  /// [SessionEvent.signedOut]. Never throws.
  Future<void> signOut({bool allDevices = false});

  /// Mirrors the server's latest answers (GET /me, eligibility check).
  /// A null argument leaves that value unchanged. Reset on sign-out.
  void applyServerState({
    bool? hasAcceptedCurrentDisclosures,
    bool? isRealMoneyEligible,
    bool? isPro,
  });

  /// Broadcast stream.
  Stream<SessionEvent> get events;
}

/// The token endpoints. Implementations call them without the auth
/// interceptor and throw only `AppException`.
abstract interface class AuthTokenApi {
  /// POST /auth/refresh with `{"refreshToken": ...}`.
  Future<AuthTokens> refresh(String refreshToken);

  /// POST /auth/logout, or /auth/logout-all when [allDevices], with
  /// `{"refreshToken": ...}`.
  Future<void> logout({required String refreshToken, required bool allDevices});
}
```

### 3.6 `lib/core/security/app_check_service.dart` (owner: device)

```dart
enum AppCheckStatus {
  /// Not configured on this platform or flavour (iOS until a
  /// GoogleService-Info.plist exists, or Firebase failed to start).
  disabled,

  /// Activated; tokens may still be unavailable (e.g. an unregistered debug
  /// token), in which case [AppCheckService.getToken] returns null.
  active,

  /// Activation threw.
  failed,
}

/// Firebase App Check: Play Integrity in release builds, the debug provider in
/// debug and profile builds. The backend enforces the token; the app only
/// attaches it.
abstract interface class AppCheckService {
  AppCheckStatus get status;

  /// Never throws; a failure sets [status] to [AppCheckStatus.failed].
  Future<void> activate();

  /// The token for the X-Firebase-AppCheck header, or null when disabled or
  /// unavailable. Never throws, never waits longer than 5 seconds. Never log
  /// the token.
  Future<String?> getToken();
}
```

### 3.7 `lib/core/security/rasp_service.dart` (owner: device)

```dart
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
```

### 3.8 `lib/core/security/screen_protection_service.dart` (owner: device)

```dart
/// Blocks screenshots and screen recording (FLAG_SECURE) on Android while at
/// least one holder has called [acquire] without a matching [release]. A no-op
/// on other platforms; iOS uses the app-switcher privacy cover instead.
abstract interface class ScreenProtectionService {
  bool get isProtected;

  /// Never throws.
  Future<void> acquire();

  /// Never throws. Extra releases are ignored.
  Future<void> release();
}
```

### 3.9 `lib/core/security/biometric_service.dart` (owner: device)

```dart
/// Why the user is asked to authenticate. Each value has a translation key
/// for the system prompt.
enum BiometricReason {
  unlockApp('biometric.reason.unlock_app'),
  sensitiveAction('biometric.reason.sensitive_action');

  BiometricReason(this.messageKey);

  final String messageKey;
}

enum BiometricResult {
  success,

  /// The user or the system dismissed the prompt.
  cancelled,

  /// No biometric hardware and no device passcode.
  unavailable,

  /// Too many failed attempts; the device must be unlocked first.
  lockedOut,

  /// Any other error.
  failed,
}

/// Biometrics with device-passcode fallback (`local_auth`).
abstract interface class BiometricService {
  /// True when biometrics or a device passcode can be used. Never throws.
  Future<bool> isAvailable();

  /// Never throws.
  Future<BiometricResult> authenticate(BiometricReason reason);
}
```

### 3.10 `lib/core/security/app_lock_service.dart` (owner: device)

```dart
import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:foresight/core/security/biometric_service.dart';
import 'package:get/get.dart';

/// Locks a signed-in app after inactivity (default 5 minutes) and on a cold
/// start with a restored session. Unlocking needs biometrics or the device
/// passcode. Never locks a signed-out user, and never locks when the device
/// has neither biometrics nor a passcode.
abstract interface class AppLockService {
  /// Observed by the lock overlay.
  RxBool get isLocked;

  bool get isEnabled;

  Duration get timeout;

  /// Reads the settings and locks a restored session if enabled. Call once at
  /// startup, after `SessionManager.restore()`. Never throws.
  Future<void> init();

  /// Shows the system prompt and clears [isLocked] on
  /// [BiometricResult.success], or on [BiometricResult.unavailable] (the
  /// device can no longer authenticate at all). Never throws.
  Future<BiometricResult> unlock();

  /// Persists the setting (the toggle arrives with Profile in Sprint 5).
  Future<void> setEnabled({required bool enabled});

  /// Records when the app went to the background and locks on resume when
  /// [timeout] has passed. The implementation wires itself to the app
  /// lifecycle; tests call this directly.
  void handleLifecycle(AppLifecycleState state);
}
```

## 4. Owner specifications

Signatures in this section are binding (names, parameters, return types). Bodies and private
helpers are up to the owner. `AppLogger logger = const SilentLogger()` is the default for every
optional logger parameter.

### 4.1 network

#### 4.1.1 `ErrorMapper` (`lib/core/errors/error_mapper.dart`)

```dart
abstract final class ErrorMapper {
  /// Never returns a type that carries server text.
  static AppException fromDio(DioException error);

  /// AppException → AppFailure (table below); anything else → UnknownFailure.
  static AppFailure toFailure(Object error);

  /// For repositories: runs [body], returns Ok, or Err(toFailure(e)) for any
  /// thrown object. Non-AppException errors are logged as a warning with
  /// their runtimeType only.
  static Future<Result<T>> guard<T>(
    Future<T> Function() body, {
    AppLogger logger = const SilentLogger(),
  });
}
```

`fromDio` rules, in order:

1. `error.error is AppException` → return it (interceptors put typed exceptions there).
2. `connectionTimeout`, `sendTimeout`, `receiveTimeout` → `RequestTimeoutException`.
3. `badCertificate` → `CertificatePinningException`.
4. `connectionError`, or `unknown` with a `SocketException` / `HandshakeException` / `TlsException` → `NetworkException`.
5. `cancel` → `UnknownException`.
6. `badResponse` by status, reading the assumed error envelope
   `{"error": {"code": "<code>", "fields": ["<fieldName>", ...]}}` (any message text is ignored):
   - 401 → `UnauthorizedException`
   - 403 + code `region_not_allowed` → `ForbiddenRegionException`
   - 403 + code `integrity_check_failed` → `IntegrityException`
   - other 403 → `ServerException(statusCode: 403)`
   - 400 or 422 → `ValidationException(fields: <names from error.fields, strings only>)`
   - 429 → `RateLimitedException(retryAfter: <Retry-After header as whole seconds, else null>)`
   - 500–599 → `ServerException(statusCode: s)`
   - anything else → `UnknownException`
7. Anything else → `UnknownException`.

The envelope and both codes are **assumptions for the backend team**; mark them
`// TODO(backend): confirm the error envelope and codes`.

`toFailure` table: Network → `NetworkFailure`; RequestTimeout → `TimeoutFailure`;
CertificatePinning → `NetworkFailure` (never claim the device is compromised for a network
attack); Unauthorized → `UnauthorizedFailure`; ForbiddenRegion → `ForbiddenRegionFailure`;
Integrity → `IntegrityFailure`; RateLimited → `RateLimitedFailure`; Validation →
`ValidationFailure`; Server → `ServerFailure`; Unknown → `UnknownFailure`; non-AppException →
`UnknownFailure`. Use an exhaustive `switch` on the sealed type.

#### 4.1.2 `ApiEndpoints` (`lib/core/network/api_endpoints.dart`)

`abstract final class ApiEndpoints` with `static const` paths (leading `/`, relative to the
`/v1` base) for every row of build spec section 7, and static functions for parameterised paths:

```dart
static const otpRequest = '/auth/otp/request';
static const otpVerify = '/auth/otp/verify';
static const social = '/auth/social';
static const refresh = '/auth/refresh';
static const logout = '/auth/logout';
static const logoutAll = '/auth/logout-all';
static const me = '/me';
static const consents = '/me/consents';
static const eligibilityCheck = '/eligibility/check';
static const config = '/config';
static const markets = '/markets';
static String market(String ticker) => '/markets/${Uri.encodeComponent(ticker)}';
static String orderbook(String ticker) => '${market(ticker)}/orderbook';
static String candles(String ticker) => '${market(ticker)}/candles';
static const practiceOrders = '/practice/orders';
static const practicePortfolio = '/practice/portfolio';
static String practicePosition(String ticker) => '/practice/positions/${Uri.encodeComponent(ticker)}';
static String closePracticePosition(String ticker) => '${practicePosition(ticker)}/close';
static const practiceActivity = '/practice/activity';
static const alerts = '/alerts';
static const devices = '/devices';
static String aiBrief(String ticker) => '/ai-brief/${Uri.encodeComponent(ticker)}';
static const referrals = '/referrals';
static const friendsLeaderboard = '/leaderboard/friends';
static const limits = '/limits';
```

No hosts here: hosts live only in `Env`.

#### 4.1.3 Certificate pinning (`lib/core/network/certificate_pinning.dart`)

Pin format: base64 of SHA-256 over the DER `SubjectPublicKeyInfo` of the server's leaf
certificate (same as the classic HPKP `pin-sha256`). Compute a pin with:

```sh
openssl s_client -connect HOST:443 -servername HOST </dev/null 2>/dev/null \
  | openssl x509 -pubkey -noout | openssl pkey -pubin -outform der \
  | openssl dgst -sha256 -binary | base64
```

```dart
final class PinningConfig {
  /// [hosts]: exact host names the pins apply to. [pins]: primary + backup.
  /// Throws ArgumentError when exactly one pin is given (a backup is
  /// required), when a pin is not base64 of 32 bytes, or when pins are given
  /// with no hosts.
  PinningConfig({required Set<String> hosts, required Set<String> pins});

  /// No pinning (dev with mock data, and staging/prod until pins exist).
  const PinningConfig.disabled();

  final Set<String> hosts;
  final Set<String> pins;

  /// True when pins are configured. Enforcement switches on automatically
  /// as soon as staging/prod get a primary and a backup pin.
  bool get isEnforced;

  bool appliesTo(String host); // isEnforced && hosts.contains(host)
}

final class CertificatePinner {
  /// [context] and [onBadCertificate] exist for tests only (self-signed
  /// fixtures); production passes neither, so normal CA and host-name
  /// validation always run before the pin check.
  CertificatePinner(
    this.config, {
    @visibleForTesting SecurityContext? context,
    @visibleForTesting bool Function(X509Certificate certificate)? onBadCertificate,
  });

  final PinningConfig config;

  /// base64(SHA-256(SubjectPublicKeyInfo DER)) of an X.509 DER certificate.
  /// Throws FormatException for malformed DER.
  static String spkiSha256Base64(Uint8List certificateDer);

  bool matches(Uint8List certificateDer);

  /// HTTPS only (an http:// URI throws CertificatePinningException), proxy
  /// forced to DIRECT, and, for hosts where [PinningConfig.appliesTo] is true,
  /// the pin checked right after the TLS handshake and before any HTTP byte is
  /// written. On mismatch the socket is destroyed and
  /// CertificatePinningException is thrown. Sprint 3 reuses this client for
  /// the WebSocket (`IOWebSocketChannel.connect(..., customClient:)`).
  HttpClient createHttpClient();

  /// IOHttpClientAdapter(createHttpClient: createHttpClient).
  HttpClientAdapter createAdapter();
}
```

Implementation (verified in the probe): `client.connectionFactory = (uri, proxyHost, proxyPort)
async { final task = await SecureSocket.startConnect(uri.host, uri.port, context: context,
onBadCertificate: onBadCertificate); return ConnectionTask.fromSocket(task.socket.then((s) {
check s.peerCertificate?.der ... }), task.cancel); }`. SPKI extraction is a ~40-line DER walk:
Certificate SEQUENCE → tbsCertificate SEQUENCE → skip optional `[0]` version (tag 0xA0), serial,
signature, issuer, validity, subject → the next TLV is SubjectPublicKeyInfo (return its full TLV
bytes, header included). Handle long-form lengths. Do not use Dio's `validateCertificate`: it runs
after the request (with its Authorization header) has already been sent.

Rotation plan (the integrator copies it into README): ship two pins, the current key and a
pre-generated backup key held offline; before rotating the server key, release an app version
whose pin set contains the new key; keep the old pin until that version's adoption is high
enough; never ship a single pin. `// TODO(backend): add primary and backup pins for staging and
prod once the hosts exist.`

#### 4.1.4 Dio, interceptors and the API client

```dart
final class RetryPolicy {
  const RetryPolicy({
    this.maxRetries = 3,
    this.baseDelay = const Duration(milliseconds: 500),
    this.maxDelay = const Duration(seconds: 8),
  });
  final int maxRetries;
  final Duration baseDelay;
  final Duration maxDelay;

  /// Full jitter: random in [0, min(maxDelay, baseDelay * 2^attempt)].
  /// A Retry-After value, when present, wins (capped at maxDelay).
  Duration delayFor(int attempt, {Duration? retryAfter, required Random random});
}

final class DioFactory {
  DioFactory({
    required Env env,
    required CertificatePinner pinner,
    required AppCheckService appCheck,
    AppLogger logger = const SilentLogger(),
    /// Appended after the network interceptors in this order:
    /// [RedactingLogInterceptor (debug builds only), MockApiInterceptor (mock only)].
    List<Interceptor> trailingInterceptors = const <Interceptor>[],
    @visibleForTesting HttpClientAdapter? adapter,
    Uuid uuid = const Uuid(),
    RetryPolicy retryPolicy = const RetryPolicy(),
  });

  /// For /auth/refresh and /auth/logout: no AuthInterceptor.
  Dio createAuthDio();

  /// The full chain, AuthInterceptor bound to [tokens].
  Dio createApiDio(TokenProvider tokens);
}
```

Both Dio instances: `baseUrl = env.apiBaseUrl.toString()`, `connectTimeout` 10 s,
`receiveTimeout` 20 s, `sendTimeout` 20 s, `responseType: ResponseType.json`,
`contentType: Headers.jsonContentType`, adapter `adapter ?? pinner.createAdapter()`.
Interceptor order (requests run top to bottom):

1. `RequestIdInterceptor(uuid: uuid)` — sets `X-Request-Id` to a UUID v4 only if absent (a retry keeps its id).
2. `AppCheckInterceptor(appCheck)` — **only when `!env.useMockData`** (no backend to verify it, and it would add a Firebase round trip to every mock call). Sets `X-Firebase-AppCheck` when `getToken()` returns a token; sends the request without the header otherwise. Never blocks longer than the App Check service allows (5 s).
3. `AuthInterceptor(tokens: tokens, dio: dio)` — api Dio only.
4. `RetryInterceptor(dio: dio, policy: retryPolicy)`.
5. the `trailingInterceptors`, in the given order.

`AuthInterceptor extends Interceptor` (not `QueuedInterceptor`; single-flight lives in the
session) with constructor `AuthInterceptor({required TokenProvider tokens, required Dio dio,
Duration refreshLeeway = const Duration(seconds: 30)})`:

- `extra[ApiExtras.skipAuth] == true` → pass through untouched.
- Before sending: if `tokens.accessTokenExpiresWithin(refreshLeeway)`, `await tokens.refreshTokens()` first. Then set `Authorization: Bearer <accessToken>` when a token exists.
- On a 401 response for a request that had an `Authorization` header and no `extra[ApiExtras.authRetried]`:
  - if the token on the request differs from `tokens.accessToken` (another request already refreshed), retry once with the current token;
  - else `await tokens.refreshTokens()`; on true retry once with `extra[authRetried] = true` through `dio.fetch` and resolve with its response; on false reject with `DioException(error: const UnauthorizedException())`.
- A 401 on the retry is rejected the same way (no loop).

`RetryInterceptor({required Dio dio, RetryPolicy policy = const RetryPolicy(), Future<void> Function(Duration)? delay, Random? random})`:
retries on `connectionError`, `connectionTimeout`, `receiveTimeout`, and responses 429 and 500–599,
**only** when the method is GET, HEAD, OPTIONS, PUT or DELETE, or the request carries an
`Idempotency-Key` header. Never retries 401/4xx (other than 429), never retries a
`CertificatePinningException`. Tracks attempts in `extra[ApiExtras.retryAttempt]`.

```dart
final class DioApiClient implements ApiClient {
  DioApiClient(Dio dio);
}
```

`DioApiClient`: `authenticated: false` sets `extra[ApiExtras.skipAuth] = true`;
`idempotencyKey` sets the `Idempotency-Key` header; query values `null` are dropped; returns
`response.data` (empty body / 204 → null); catches `DioException` and throws
`ErrorMapper.fromDio(e)`; a non-JSON body throws `UnknownException`.

```dart
final class DioAuthTokenApi implements AuthTokenApi {
  DioAuthTokenApi(Dio authDio, {DateTime Function()? now});
}
```

Calls `ApiEndpoints.refresh` / `logout` / `logoutAll` with `extra[skipAuth] = true`, parses
`AuthTokens.fromJson(json, receivedAt: now())`, maps `DioException` with `ErrorMapper.fromDio`,
a `FormatException` to `UnknownException`.

#### 4.1.5 Secure storage

```dart
final class FlutterSecureStorageService implements SecureStorageService {
  FlutterSecureStorageService({
    FlutterSecureStorage? storage,
    AppLogger logger = const SilentLogger(),
  });

  /// iOS: KeychainAccessibility.first_unlock_this_device. Android: the v11
  /// defaults (Keystore-backed). Exposed so a test can assert it.
  static const FlutterSecureStorage defaultStorage = FlutterSecureStorage(
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock_this_device),
  );
}
```

`read` catches everything and returns null (logging a warning without the value). `write`/`delete`
wrap failures in `UnknownException`. `wipe` deletes each `SecureKey` individually, continuing past
failures. Keys are always `SecureKey.storageKey`.

#### 4.1.6 Session (`lib/core/services/secure_session_service.dart`)

```dart
final class SecureSessionService implements SessionManager {
  SecureSessionService({
    required SecureStorageService storage,
    required AuthTokenApi tokenApi,
    AppLogger logger = const SilentLogger(),
    DateTime Function()? now,
  });
}
```

- `isAuthenticated` ⇔ a refresh token is held in memory. The three server flags default to false
  and reset on sign-out/expiry; they are never persisted (the server is asked again).
- `restore()` reads the three token keys; an unparseable expiry counts as expired (refresh on first
  call); a missing refresh token means signed out (and stale access/expiry keys are deleted).
- `signIn` writes all three keys, then updates memory, then emits `signedIn`.
- `refreshTokens()` is single-flight (one shared `Future` while in flight). Success persists the
  rotated refresh token and the new access token/expiry. `UnauthorizedException` (or
  `ServerException(statusCode: 403)`) from the API → wipe storage + memory, emit `expired`,
  return false. Any other failure (offline, timeout, 5xx) → keep the session, return false.
  Signed out → return false without a call.
- `signOut` → best-effort `tokenApi.logout` (errors logged, swallowed), then **always**
  `storage.wipe()`, clear memory, emit `signedOut`.
- `events` is a broadcast stream. No token ever appears in a log line or `toString`.
- Push-token unregistration and DB-cache wiping on sign-out arrive with those features
  (`// TODO(sprint-5)`, `// TODO(sprint-3)`).

#### 4.1.7 network test helpers

- `test/helpers/tls_fixtures.dart`: two self-signed EC P-256 certificates for `localhost` /
  `127.0.0.1` (100-year validity) with their private keys and pins, as `const String` PEM values,
  plus `const String goodPin`, `otherPin`. Generate once with the commands below and paste the
  output; put the commands in the file's doc comment. These keys protect nothing (localhost test
  server only); say so in the comment.

  ```sh
  openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes \
    -keyout good.key.pem -out good.cert.pem -days 36500 -subj "/CN=localhost" \
    -addext "subjectAltName=DNS:localhost,IP:127.0.0.1"
  openssl x509 -in good.cert.pem -pubkey -noout | openssl pkey -pubin -outform der \
    | openssl dgst -sha256 -binary | base64
  ```
  (repeat for `other`). Use `SecurityContext()..useCertificateChainBytes(...)..usePrivateKeyBytes(...)`
  for `HttpServer.bindSecure`.
- `FakeSecureStorageService`: a `Map<SecureKey, String>`, plus a switch to make writes throw.
- `FakeSessionManager extends FakeSessionService implements SessionManager`: settable token,
  counts `refreshTokens` calls, a configurable refresh result, a `StreamController<SessionEvent>`.

### 4.2 device

#### 4.2.1 App Check

```dart
final class AppCheckConfig {
  const AppCheckConfig({required this.enabled});
  final bool enabled;
}

/// Thin seam over firebase_app_check so tests need no plugin.
abstract interface class AppCheckGateway {
  Future<void> activate({required bool useDebugProvider});
  Future<String?> getToken();
}

/// Resolves FirebaseAppCheck.instance lazily (inside each call), because the
/// getter throws when Firebase is not initialised.
final class FirebaseAppCheckGateway implements AppCheckGateway {
  const FirebaseAppCheckGateway();
}

final class FirebaseAppCheckService implements AppCheckService {
  FirebaseAppCheckService({
    AppCheckGateway gateway = const FirebaseAppCheckGateway(),
    AppLogger logger = const SilentLogger(),
    bool useDebugProvider = !kReleaseMode,
    Duration tokenTimeout = const Duration(seconds: 5),
  });
}

final class DisabledAppCheckService implements AppCheckService {
  const DisabledAppCheckService(); // status disabled, getToken → null
}
```

`FirebaseAppCheckGateway.activate`: `providerAndroid: useDebugProvider ? const
AndroidDebugProvider() : const AndroidPlayIntegrityProvider()`, `providerApple: useDebugProvider ?
const AppleDebugProvider() : const AppleAppAttestWithDeviceCheckFallbackProvider()` (Apple is
unused until iOS gets Firebase). `FirebaseAppCheckService` starts `disabled`, becomes `active`
after a successful `activate()`, `failed` if it throws; `getToken()` returns null unless active,
returns null on any error or after `tokenTimeout`, and never logs the token. The integrator
decides between the two classes (Firebase available and `env.appCheck.enabled`).

#### 4.2.2 RASP

```dart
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
  bool isConfiguredFor(TargetPlatform platform);
}

/// Seam over Talsec.instance so tests need no plugin.
abstract interface class TalsecGateway {
  Future<void> attachListener(ThreatCallback callback);
  Future<void> start(TalsecConfig config);
}

final class FreeRaspTalsecGateway implements TalsecGateway {
  const FreeRaspTalsecGateway();
}

final class FreeRaspService implements RaspService {
  FreeRaspService({
    required RaspConfig config,
    required SecurityEventReporter reporter,
    TalsecGateway gateway = const FreeRaspTalsecGateway(),
    AppLogger logger = const SilentLogger(),
    TargetPlatform? platform, // defaults to defaultTargetPlatform
  });
}

final class NoopRaspService implements RaspService {
  const NoopRaspService(); // notConfigured, nothing detected
}

final class LoggingSecurityEventReporter implements SecurityEventReporter {
  const LoggingSecurityEventReporter({AppLogger logger = const SilentLogger()});
  // logs 'security signal: <name>' at warning. TODO(backend): POST the
  // signal once an endpoint exists in the backend contract.
}
```

`FreeRaspService.start()`: if `!config.isConfiguredFor(platform)` → status `notConfigured`, log one
info line, never touch the gateway. Otherwise build `TalsecConfig(watcherMail:, isProd:,
androidConfig: AndroidConfig(packageName:, certificateHashes:), iosConfig: IOSConfig(appBundleIds:,
appTeamId:))` (only the config for the current platform; `killOnBypass` stays false), attach a
`ThreatCallback` that maps every callback to a `SecuritySignal` (onPrivilegedAccess →
privilegedAccess, onDebug → debugger, onSimulator → simulator, onHooks → hooks, onAppIntegrity →
appIntegrity, onUnofficialStore → unofficialStore, onDeviceBinding → deviceBinding,
onObfuscationIssues → obfuscationIssues, onDevMode → devMode, onAdbEnabled → adbEnabled,
onPasscode → passcodeNotSet, onSecureHardwareNotAvailable → secureHardwareNotAvailable,
onBootloader → bootloader, onAutomation → automation, onMultiInstance → multiInstance,
onScreenshot → screenshot, onScreenRecording → screenRecording, onSystemVPN → systemVpn; ignore
onMalware, onDeviceID, onUnsecureWifi, onTimeSpoofing, onLocationSpoofing, onOngoingCall), then
`start`. Status `running` on success, `failed` if anything throws. Each new signal: add to
`detected`, emit on `signals`, call `reporter.report` once. Nothing is enforced client-side in
Phase 1 (the warning UI is Sprint 2, disabling Pro purchases is Sprint 5).

#### 4.2.3 Screen protection

```dart
final class MethodChannelScreenProtectionService implements ScreenProtectionService {
  MethodChannelScreenProtectionService({
    MethodChannel channel = const MethodChannel('foresight/screen_protection'),
    AppLogger logger = const SilentLogger(),
    TargetPlatform? platform, // defaults to defaultTargetPlatform
  });
}
```

Reference count; on 0 → 1 invoke `setSecure` with `{'enabled': true}`, on 1 → 0 with
`{'enabled': false}`. Not Android → count only, no channel call. Channel errors are logged and
swallowed.

`MainActivity.kt` (verified to build in the probe):

```kotlin
package com.technamah.foresight

import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// FlutterFragmentActivity: required by local_auth.
class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "foresight/screen_protection")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "setSecure" -> {
                        if (call.argument<Boolean>("enabled") == true) {
                            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        } else {
                            window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
```

`ScreenProtected({required ScreenProtectionService service, required Widget child})`: a
`StatefulWidget` calling `service.acquire()` in `initState` and `service.release()` in `dispose`.

`ScreenProtectionMiddleware({ScreenProtectionService? service, super.priority})` extends
`GetMiddleware`; resolves `service ?? Get.find<ScreenProtectionService>()` lazily (same pattern as
`AuthMiddleware`); overrides only `onPageBuilt(page) => ScreenProtected(service: ..., child:
page)`. No redirect, so the redirect-walk test is unaffected.

#### 4.2.4 Biometrics

```dart
final class LocalAuthBiometricService implements BiometricService {
  LocalAuthBiometricService({
    LocalAuthentication? auth,
    AppLogger logger = const SilentLogger(),
    String Function(String key)? translate, // defaults to (k) => k.tr
  });
}
```

`isAvailable()` → `auth.isDeviceSupported()` (true when biometrics **or** a passcode exist),
false on any error. `authenticate` → `auth.authenticate(localizedReason:
translate(reason.messageKey), biometricOnly: false, persistAcrossBackgrounding: true)`; true →
success, false → cancelled; `LocalAuthException` codes: userCanceled, systemCanceled, timeout,
uiUnavailable, authInProgress → cancelled; noCredentialsSet, noBiometricHardware,
noBiometricsEnrolled (with no passcode it is unavailable) → unavailable; temporaryLockout,
biometricLockout → lockedOut; biometricHardwareTemporarilyUnavailable and anything else → failed.
Any other exception → failed.

#### 4.2.5 App lock

```dart
final class DefaultAppLockService implements AppLockService {
  DefaultAppLockService({
    required SessionManager session,
    required BiometricService biometrics,
    required SecureStorageService storage,
    AppLogger logger = const SilentLogger(),
    DateTime Function()? now,
    Duration defaultTimeout = const Duration(minutes: 5),
    bool listenToLifecycle = true, // false in tests
  });

  /// Cancels the lifecycle listener and the session subscription.
  void dispose();
}
```

- `init()`: reads `SecureKey.appLockEnabled` (missing → true) and
  `SecureKey.appLockTimeoutSeconds` (missing/invalid → `defaultTimeout`); subscribes to
  `session.events` (signedOut/expired → `isLocked.value = false`); when `listenToLifecycle`, creates
  an `AppLifecycleListener(onStateChange: handleLifecycle)`; then locks if `isEnabled &&
  session.isAuthenticated && await biometrics.isAvailable()` (cold start with a restored session).
- `handleLifecycle`: on `hidden`/`paused` record `now()` once (keep the first timestamp); on
  `resumed`, if a timestamp exists and `now() - timestamp >= timeout` and the same three
  conditions hold, lock; clear the timestamp. `inactive` alone (notification shade, system
  dialogs, the biometric prompt itself) never starts the timer.
- `unlock()`: if not locked → success. Otherwise `biometrics.authenticate(BiometricReason.unlockApp)`;
  success or unavailable → unlock; return the result. A second call while one is in flight
  returns the same future.
- `setEnabled` persists `'true'`/`'false'`; disabling also unlocks.

`AppLockViewModel extends GetxController` with `AppLockViewModel({required AppLockService lock})`:
`RxBool get isLocked` (the service's), `final isBusy = false.obs`, `final errorKey = RxnString()`,
`Future<void> unlock()` (sets busy, calls `lock.unlock()`, maps lockedOut →
`'app_lock.locked_out'`, failed → `'app_lock.failed'`, cancelled/success/unavailable → null).
It does **not** prompt automatically on `onReady` (avoids a prompt loop when the user cancels).

`AppLockView extends GetView<AppLockViewModel>` with `const AppLockView({required this.child,
super.key})`: a `Stack` with the child (wrapped in `ExcludeSemantics(excluding: locked)` and
`IgnorePointer(ignoring: locked)`) and, when locked, an opaque full-screen `Material` using theme
colours: lock icon with a semantics label, `'app_lock.title'.tr`, `'app_lock.message'.tr`, the
error text when `errorKey` is set, and a full-width `FilledButton` `'app_lock.unlock'.tr` (min
height 52, disabled while busy). Narrow `Obx` scopes. Must lay out without overflow at 200% text
scale on a 390 × 844 screen. The view sits above the Navigator (in `GetMaterialApp.builder`), so it
must not depend on a route.

`PrivacyCover({required Widget child, bool? enabled, super.key})`: `enabled` defaults to
`defaultTargetPlatform == TargetPlatform.iOS`. When enabled, an `AppLifecycleListener` shows an
opaque cover (surface colour, centred `'app.name'.tr`) on `inactive`, `hidden` and `paused`, and
removes it on `resumed`. When disabled it returns `child` and registers no listener.

#### 4.2.6 device test helpers

`FakeAppCheckService` (settable status/token), `FakeRaspService` (settable detected set, a
controller for `signals`), `FakeScreenProtectionService` (counts acquire/release),
`FakeBiometricService` (queued results, settable availability), `FakeAppLockService` (an `RxBool`,
records calls, configurable unlock result).

### 4.3 data

#### 4.3.1 Redactor (`lib/core/security/redactor.dart`)

```dart
final class Redactor {
  const Redactor();

  static const mask = '[REDACTED]';

  /// Redacts free text.
  String redact(String input);

  /// Deep copy of decoded JSON with sensitive keys masked and every string
  /// passed through [redact].
  Object? redactJson(Object? value);
}
```

Free-text rules (all case-insensitive, applied in this order):

1. `Bearer <anything up to whitespace>` → `Bearer [REDACTED]`.
2. JWT-like `eyJ[\w-]+\.[\w-]+\.[\w-]+` → mask.
3. `key=value`, `key: value`, `"key": "value"` and `key=value` inside query strings, where key is a
   sensitive key (list below) → the value becomes the mask, the key stays.
4. Emails → mask.
5. UUIDs (`8-4-4-4-12` hex) → mask (covers request ids, idempotency keys, device ids).
6. Our id prefixes `usr_…`, `ord_…`, `act_…` → mask.
7. Phone-like numbers: `\+?\d(?:[\s-]?\d){8,14}` (9 to 15 digits) → mask. ISO dates
   (`2026-12-11`, 8 digits) and times must survive; long unix timestamps may be masked (fine).

Sensitive keys (compare after lower-casing and removing `_` and `-`): `token`, `accesstoken`,
`refreshtoken`, `idtoken`, `apptoken`, `appchecktoken`, `xfirebaseappcheck`, `pushtoken`,
`devicetoken`, `authorization`, `password`, `secret`, `otp`, `code`, `idempotencykey`, `email`,
`phone`, `phonenumber`, `dateofbirth`, `dob`, `lat`, `lng`, `lon`, `latitude`, `longitude`,
`location`, `address`, `displayname`, `firstname`, `lastname`, `fullname`, `name`, `id`, `userid`.

Must stay readable: market tickers (`SAMPLE-CPI-27JAN`), prices (`0.42`), HTTP methods, paths
without ids, status codes, ISO-8601 timestamps.

#### 4.3.2 Logger (`lib/core/utils/logger.dart`, contract + implementation)

```dart
typedef LogSink = void Function(LogLevel level, String message);

final class RedactingLogger implements AppLogger {
  RedactingLogger({
    Redactor redactor = const Redactor(),
    LogLevel? minLevel, // default: kReleaseMode ? LogLevel.warning : LogLevel.debug
    LogSink? sink,      // default: dart:developer log(name: 'foresight', level: ...)
  });
}
```

Drops anything below `minLevel`. Every message is redacted. `error` objects are rendered as
`runtimeType: redact(error.toString())`. Stack traces are appended only when `minLevel` is
`debug`. No other logging (`print`, `debugPrint`) anywhere in new code; `avoid_print` is on.

#### 4.3.3 `RedactingLogInterceptor` (`lib/core/network/interceptors/log_interceptor.dart`)

`RedactingLogInterceptor({required AppLogger logger})` extends `Interceptor`. Debug level only:
`→ GET /markets?category=economy&q=[REDACTED]` on request (every query value except `category`,
`status`, `range` and `cursor` is masked), `← 200 GET /markets 123ms` on response, `✕ 503 GET
/markets 123ms` (or the `DioExceptionType` name) on error. Never logs headers or bodies. The
integrator adds it only when `!kReleaseMode`.

#### 4.3.4 Mock data source (HTTP-level fixtures)

Decision: mocks sit at the HTTP layer as the last Dio interceptor, so every remote data source
written in Sprints 2–5 runs unchanged against fixtures in the dev flavour (`Env.useMockData`), and
the real interceptors (request id, auth, retry, logging, error mapping) are exercised too.

```dart
final class FixtureLoader {
  FixtureLoader({AssetBundle? bundle}); // default rootBundle
  /// Decoded JSON of assets/mocks/<relativePath>. Throws FlutterError when
  /// missing, FormatException when not JSON.
  Future<Object?> loadJson(String relativePath);
}

final class MockRoute {
  const MockRoute({
    required this.method,
    required this.pattern,       // RegExp over options.path, anchored ^...$
    this.fixture,                // relative to assets/mocks; null → empty body
    this.status = 200,
    this.fixtureForMatch,        // e.g. detail/<ticker>.json
    this.substituteTicker = false, // write match group 1 into "ticker"
  });
  final String method;
  final RegExp pattern;
  final String? fixture;
  final int status;
  final String Function(RegExpMatch match)? fixtureForMatch;
  final bool substituteTicker;
}

abstract final class MockRoutes {
  static final List<MockRoute> all = <MockRoute>[...];
}

final class MockApiInterceptor extends Interceptor {
  MockApiInterceptor({
    required FixtureLoader fixtures,
    List<MockRoute>? routes, // default MockRoutes.all
    Duration latency = const Duration(milliseconds: 250),
    Future<void> Function(Duration)? delay, // default Future<void>.delayed
  });
}
```

`onRequest` matches `(options.method, options.path)` against the routes, waits `latency`, and
resolves with `Response(statusCode: status, data: json)`. Unknown route, or a ticker without a
detail fixture → `handler.reject(DioException(type: badResponse, response: 404 with
{"error":{"code":"not_found"}}))`. A loader failure → reject with a 500 response. `GET
/markets?cursor=page_2` serves `list_page_2.json`; any other cursor or none serves `list.json`.
It never calls `handler.next` for a matched route, so no request leaves the device in mock mode.

Routes (ticker group `([A-Z0-9][A-Z0-9._-]{1,63})`):

| Method | Path | Status | Fixture |
| --- | --- | --- | --- |
| POST | `/auth/otp/request` | 200 | `auth/otp_request.json` |
| POST | `/auth/otp/verify` | 200 | `auth/otp_verify.json` |
| POST | `/auth/social` | 200 | `auth/otp_verify.json` |
| POST | `/auth/refresh` | 200 | `auth/refresh.json` |
| POST | `/auth/logout` | 204 | none |
| POST | `/auth/logout-all` | 204 | none |
| GET | `/me` | 200 | `account/me.json` |
| GET | `/config` | 200 | `config/config.json` |
| POST | `/eligibility/check` | 200 | `eligibility/check.json` |
| GET | `/markets` | 200 | `markets/list.json` / `markets/list_page_2.json` |
| GET | `/markets/{ticker}` | 200 | `markets/detail/{ticker}.json` |
| GET | `/markets/{ticker}/orderbook` | 200 | `markets/orderbook.json` (ticker substituted) |
| GET | `/markets/{ticker}/candles` | 200 | `markets/candles.json` (ticker and `range` query substituted) |
| POST | `/practice/orders` | 201 | `practice/order_filled.json` |
| GET | `/practice/portfolio` | 200 | `practice/portfolio.json` |
| GET | `/practice/positions/{ticker}` | 200 | `practice/position.json` (ticker substituted) |
| POST | `/practice/positions/{ticker}/close` | 200 | `practice/position_closed.json` (ticker substituted) |
| GET | `/practice/activity` | 200 | `practice/activity.json` |

Alerts, AI brief, referrals, leaderboard, limits and devices get fixtures in the sprint that
builds them.

#### 4.3.5 Fixture schemas

General rules: camelCase keys (matching section 7's eligibility example); **prices and point
amounts are decimal strings** (`"0.42"`, `"10000.00"`), never floats; counts are integers;
timestamps are ISO-8601 UTC strings ending in `Z`; enums are lower_snake strings. All data is
obviously sample data: every ticker starts with `SAMPLE-`, every title starts with `[Sample] `,
every person is fictional, emails use `example.com`, no phone numbers, no real Kalshi tickers. No
legal copy, Pro prices, product ids or fees beyond the practice fee of `"0.00"` (build spec: fee is
zero in practice). Tokens are visibly fake (`"mock-access-token-1"`).

- `auth/otp_request.json`: `{"resendAfterSeconds": 30}`
- `auth/otp_verify.json`: `{"accessToken": "mock-access-token-1", "refreshToken": "mock-refresh-token-1", "expiresIn": 900, "isNewUser": true}`
- `auth/refresh.json`: `{"accessToken": "mock-access-token-2", "refreshToken": "mock-refresh-token-2", "expiresIn": 900}`
- `account/me.json`: `{"id": "usr_sample_1", "displayName": "Sample Trader", "email": "sample.trader@example.com", "phone": null, "region": "IN", "isPro": false, "disclosures": {"currentVersion": "[TODO: legal version]", "acceptedVersion": null, "acceptedAt": null}, "createdAt": "2026-12-01T09:00:00Z"}`
- `config/config.json`: `{"featureFlags": {"realMoneyTrading": false}, "minAppVersion": "0.1.0", "attributionText": "[TODO: market data attribution copy]", "proProductIds": []}`
- `eligibility/check.json`: `{"practiceAllowed": true, "realMoneyAllowed": false, "region": "IN", "reasons": ["real_money_not_available_in_region"]}`
- Market (in `list.json`, `list_page_2.json` and each `detail/<ticker>.json`):
  `ticker`, `eventTicker`, `seriesTicker`, `category` (`economy` | `crypto` | `culture` | `weather`),
  `title`, `subtitle`, `status` (`open` | `closed` | `settled`), `yesBid`, `yesAsk`, `noBid`,
  `noAsk`, `lastPrice` (strings, 0.01–0.99), `volume`, `openInterest` (ints), `openTime`,
  `closeTime`, `expirationTime`, `rulesPrimary` (starts with `[Sample rules] `), `rulesSecondary`,
  `resolutionSource` (starts with `[Sample] `), `canCloseEarly` (bool), and in detail files only
  `previousYesPrice` (string). Invariants (tested): `yesAsk == 1 − noBid` and `noAsk == 1 − yesBid`
  to the cent (the orderbook has bids only); `openTime < closeTime <= expirationTime`.
  `list.json`: `{"markets": [3 markets], "cursor": "page_2"}`; `list_page_2.json`:
  `{"markets": [1 market], "cursor": null}`; together exactly the four tickers of section 2, one per
  category.
- `markets/orderbook.json`: `{"ticker": "SAMPLE-CPI-27JAN", "yes": [{"price": "0.41", "quantity": 120}, ...], "no": [{"price": "0.57", "quantity": 80}, ...]}`, each side sorted by price descending, bids only.
- `markets/candles.json`: `{"ticker": "...", "range": "1d", "candles": [{"start": "...Z", "open": "0.40", "high": "0.44", "low": "0.39", "close": "0.42", "volume": 310}, ...]}` (at least 24 candles, chronological, `low <= open,close <= high`).
- `practice/portfolio.json`: `{"balance": "10000.00", "unit": "practice_points", "openPositionsValue": "43.00", "forecastScore": {"brier": "0.21", "resolvedCount": 3}, "positions": [<position>]}`
- `practice/position.json` (position): `{"ticker": "...", "side": "yes", "contracts": 100, "averagePrice": "0.42", "currentPrice": "0.43", "cost": "42.00", "marketValue": "43.00", "unrealizedPnl": "1.00", "maxPayout": "100.00", "status": "open", "openedAt": "...Z"}` with `cost = contracts × averagePrice`, `marketValue = contracts × currentPrice`, `maxPayout = contracts × 1.00`.
- `practice/order_filled.json`: `{"orderId": "ord_sample_1", "status": "filled", "ticker": "SAMPLE-CPI-27JAN", "side": "yes", "contracts": 100, "averagePrice": "0.42", "cost": "42.00", "fee": "0.00", "maxPayout": "100.00", "maxLoss": "42.00", "filledAt": "...Z"}`
- `practice/position_closed.json`: `{"ticker": "...", "side": "yes", "contracts": 100, "exitPrice": "0.43", "proceeds": "43.00", "realizedPnl": "1.00", "fee": "0.00", "closedAt": "...Z"}`
- `practice/activity.json`: `{"items": [{"id": "act_sample_1", "type": "order_filled" | "position_closed" | "payout", "ticker": "...", "side": "yes" | "no", "contracts": 100, "price": "0.42", "amount": "-42.00", "occurredAt": "...Z"}, ...], "cursor": null}` (at least one of each type, newest first).

These shapes are the app's expectation of the backend. Mark them in `mock_routes.dart` with
`// TODO(backend): confirm field names and types against the real API`.

#### 4.3.6 data test helpers

- `DiskAssetBundle extends CachingAssetBundle` reading `File(key)` relative to the project root
  (tests run with the project root as the working directory); `load` returns `ByteData`, missing
  file → `FlutterError` (like `rootBundle`).
- `RecordingLogger implements AppLogger`: records `(LogLevel, String message, Object? error)`
  tuples **without** redaction, so other tests can assert what a component tried to log.

### 4.4 integrator

#### 4.4.1 Phase 0 (before the builders start)

1. Run the two `flutter pub add` commands of section 1a. Do not touch other constraints.
2. Add the flavoured mock assets to `pubspec.yaml` (dev only, so staging/prod never ship fixtures;
   verified to work), and create each folder with a `.gitkeep`:

   ```yaml
   flutter:
     uses-material-design: true
     assets:
       - path: assets/mocks/auth/
         flavors: [dev]
       - path: assets/mocks/account/
         flavors: [dev]
       - path: assets/mocks/config/
         flavors: [dev]
       - path: assets/mocks/eligibility/
         flavors: [dev]
       - path: assets/mocks/markets/
         flavors: [dev]
       - path: assets/mocks/markets/detail/
         flavors: [dev]
       - path: assets/mocks/practice/
         flavors: [dev]
   ```
   (Keep the existing comment about `default-flavor`.) `assets/fonts/` already exists and stays
   as it is.
3. Google Services plugin lines (section 1a). Nothing else in Gradle.
4. Translations keys of section 6, keeping `en_us.dart` sorted (its test enforces it).
5. The ten contract files of section 3, verbatim. Replace `lib/core/services/session_service.dart`.
6. `flutter pub get && dart format --output=none --set-exit-if-changed lib test && flutter analyze && flutter test` → all exit 0. Report to the orchestrator; then the builders start.

#### 4.4.2 `Env` (`lib/core/config/env.dart`)

Add four required fields; keep the existing ones and hosts unchanged:

```dart
final PinningConfig pinning;     // network
final AppCheckConfig appCheck;   // device
final RaspConfig rasp;           // device
final Duration appLockTimeout;   // 5 minutes in every flavour
```

| Flavour | `pinning` | `appCheck` | `rasp` |
| --- | --- | --- | --- |
| dev | `const PinningConfig.disabled()` (mock data, `.invalid` host) | `AppCheckConfig(enabled: true)` | `RaspConfig(androidPackageName: 'com.technamah.foresight.dev', iosBundleIds: ['com.technamah.foresight.dev'])` |
| staging | `PinningConfig(hosts: {'api.staging.foresight.invalid'}, pins: const {})` + `// TODO(backend): primary + backup SPKI pins` | `AppCheckConfig(enabled: true)` | same with `.staging` |
| prod | `PinningConfig(hosts: {'api.foresight.invalid'}, pins: const {})` + same TODO | `AppCheckConfig(enabled: true)` | same with no suffix |

`watcherMail`, `androidCertificateHashes` and `iosTeamId` stay unset with
`// TODO(owner): ...` comments: RASP reports `notConfigured` until the product owner provides
them (open question Q1). The pinning hosts must equal `apiBaseUrl.host` (test it, so changing a
host without its pins fails a test).

#### 4.4.3 Startup

```dart
// lib/app/startup/firebase_startup.dart
final class FirebaseStartup {
  const FirebaseStartup({
    Future<void> Function()? initializeApp, // default: Firebase.initializeApp()
    TargetPlatform? platform,               // default: defaultTargetPlatform
  });

  /// Android only (google-services.json per flavour). iOS has no
  /// GoogleService-Info.plist yet, so it returns false without calling
  /// Firebase. Never throws: an exception is logged and returns false.
  Future<bool> initialize({AppLogger logger = const SilentLogger()});
}

// lib/app/startup/app_services.dart
final class AppServices {
  const AppServices({
    required this.logger,
    required this.storage,
    required this.session,
    required this.api,
    required this.appCheck,
    required this.rasp,
    required this.screenProtection,
    required this.biometrics,
    required this.appLock,
  });
  final AppLogger logger;
  final SecureStorageService storage;
  final SessionManager session;
  final ApiClient api;
  final AppCheckService appCheck;
  final RaspService rasp;
  final ScreenProtectionService screenProtection;
  final BiometricService biometrics;
  final AppLockService appLock;
}

abstract interface class AppStartup {
  /// Never throws.
  Future<AppServices> start(Env env);
}

final class DefaultAppStartup implements AppStartup {
  DefaultAppStartup({FirebaseStartup firebase = const FirebaseStartup()});
}
```

`DefaultAppStartup.start` order:

1. `logger = RedactingLogger()`.
2. `firebaseReady = await firebase.initialize(logger: logger)`.
3. `appCheck = firebaseReady && env.appCheck.enabled ? FirebaseAppCheckService(logger: logger) : const DisabledAppCheckService()`; `await appCheck.activate()`.
4. `storage = FlutterSecureStorageService(logger: logger)`.
5. `pinner = CertificatePinner(env.pinning)`; `trailing = [if (!kReleaseMode) RedactingLogInterceptor(logger: logger), if (env.useMockData) MockApiInterceptor(fixtures: FixtureLoader())]`; `factory = DioFactory(env: env, pinner: pinner, appCheck: appCheck, logger: logger, trailingInterceptors: trailing)`.
6. `session = SecureSessionService(storage: storage, tokenApi: DioAuthTokenApi(factory.createAuthDio()), logger: logger)`; `await session.restore()`.
7. `api = DioApiClient(factory.createApiDio(session))`.
8. `rasp = FreeRaspService(config: env.rasp, reporter: LoggingSecurityEventReporter(logger: logger), logger: logger)`; `unawaited(rasp.start())` (never blocks the first frame).
9. `screenProtection = MethodChannelScreenProtectionService(logger: logger)`, `biometrics = LocalAuthBiometricService(logger: logger)`.
10. `appLock = DefaultAppLockService(session: session, biometrics: biometrics, storage: storage, logger: logger, defaultTimeout: env.appLockTimeout)`; `await appLock.init()`.

`bootstrap(Flavor flavor, {AppStartup? startup})`: `ensureInitialized`,
`assertFlavorMatchesBuild`, `env = Env.forFlavor(flavor)`, `services = await (startup ??
DefaultAppStartup()).start(env)`, `runApp(ForesightApp(initialBinding: InitialBinding(env,
services)))`. Crash-reporter error hooks stay a TODO for the sprint that adds crash reporting.

`SessionExpiryListener({required SessionManager session, required NavigationService
navigation})` with `void start()` / `void dispose()`: on `SessionEvent.expired` →
`navigation.offAllNamed(Routes.welcome)`. Register it permanently and start it in
`InitialBinding` (or as a `GetxService` with `onInit`).

#### 4.4.4 `InitialBinding`, app shell, routes

`InitialBinding(this.env, this.services)` registers, all `permanent: true` and under these exact
types: `Env`, `FeatureFlagService`, `AppLogger`, `SecureStorageService`, `SessionManager` and
`SessionService` (the same instance), `ApiClient`, `AppCheckService`, `RaspService`,
`ScreenProtectionService`, `BiometricService`, `AppLockService`, `AppLockViewModel`,
`NavigationService`, `SessionExpiryListener`.

`ForesightApp`: add `builder: (context, child) => PrivacyCover(child: AppLockView(child: child
?? const SizedBox.shrink()))`. Nothing else changes.

`AppPages`: add `ScreenProtectionMiddleware()` to the trade sheet, profile and account deletion
pages (build spec section 9: trade confirm, profile with personal data, account deletion; Phase 2
KYC/deposit/withdraw get it in Sprint 6). It has no redirect, so the redirect-walk test stays
valid.

`TestInitialBinding`: same types, every one defaulting to a fake (`FakeSessionManager`,
`FakeSecureStorageService`, a mocktail `ApiClient` or a tiny private fake, `FakeAppCheckService`,
`FakeRaspService`, `FakeScreenProtectionService`, `FakeBiometricService`, `FakeAppLockService`,
`SilentLogger`), still non-permanent; keep the existing constructor parameters working so Sprint 0
tests compile unchanged.

#### 4.4.5 README

Update: status line (Sprint 1), requirements (new packages are in `pubspec.yaml`; iOS uses Swift
Package Manager; first iOS build downloads the Firebase SDK), a **Firebase** section (three
projects `foresight-tn-dev` / `-staging` / `-prod`, Android apps registered, `google-services.json`
per flavour is client config and committed, never commit service-account keys, iOS not configured
so App Check is off on iOS), an **App Check** section (debug builds use the debug provider: copy
the debug secret that the Firebase SDK prints to logcat into Firebase Console → App Check → Apps →
Manage debug tokens for the dev and staging apps; release builds use Play Integrity, which needs
App Check registration for each Android app with the release SHA-256; enforcement happens on our
backend, which does not exist yet), a **RASP** section (freeRASP; not started until `watcherMail`
and signing-certificate hashes are configured; it sends threat telemetry to Talsec), a
**Certificate pinning** section (pin format, the openssl command, primary + backup, rotation plan
from 4.1.3, enforced automatically once pins are set; dev and mock data are unpinned), a **Mock
data** section (dev uses fixtures in `assets/mocks`, bundled only in the dev flavour; tests never
load them through `rootBundle`), and the folder-structure block (new `core/network`,
`core/security`, `data/datasources/mock`, `modules/app_lock`, `app/startup`).

## 5. Test plan per owner

Use `mocktail` for other owners' interfaces, fakes for your own. No real network (the pinning test
binds a local `HttpServer` on `127.0.0.1` only). No sleeping: inject delays/clocks or use
`fake_async`. Every new public class gets tests; aim for at least 90% line coverage of new `lib`
files (the platform one-liners in gateways excepted).

### network

- `app_exception_test`: every case constructs; fields; equality not required.
- `error_mapper_test`: every `DioExceptionType`; statuses 400, 401, 403 × {region_not_allowed,
  integrity_check_failed, other, no body}, 404, 422 with `fields`, 429 with and without
  `Retry-After` (seconds; invalid value → null), 500, 503; `error.error is AppException` passthrough;
  `SocketException` → network; `toFailure` for every `AppException` case (exhaustive, mirrors
  `test/helpers/app_failures.dart`) and for a non-AppException; `guard` Ok and Err paths and that
  it logs only the runtimeType.
- `api_endpoints_test`: every path starts with `/`, no host, parameterised paths encode the ticker.
- `certificate_pinning_test`: `spkiSha256Base64` equals the openssl pins in `tls_fixtures.dart`;
  malformed DER → `FormatException`; `PinningConfig` validation (one pin, bad base64, wrong length,
  pins without hosts); `disabled`/empty pins → not enforced; **local TLS server (good cert):
  pinner configured with `otherPin` + a second dummy valid pin, request through
  `DioApiClient(dio with pinner.createAdapter())` throws `CertificatePinningException` and the
  server's request counter stays 0 (no headers leaked)**; configured with `goodPin` + backup →
  200; host not in `hosts` → not pin-checked; `http://` URI rejected. Tests pass
  `onBadCertificate: (_) => true` (self-signed fixture; see section 1a).
- `api_client_test` (fake `HttpClientAdapter`): each verb, query (nulls dropped), JSON body,
  `Idempotency-Key`, `authenticated: false` → `extra[skipAuth]`, empty/204 → null, non-JSON →
  `UnknownException`, `DioException` → mapped `AppException`.
- `dio_factory_test`: base URL, timeouts 10/20/20 s, interceptor types and order for api and auth
  Dio, AppCheck interceptor absent when `useMockData`, trailing interceptors last and in order.
- `request_id_interceptor_test`: UUID v4 format, unique per request, preserved when present.
- `app_check_interceptor_test`: header set with token, absent with null, request continues when
  the service is slow (fake returns after its own timeout → null).
- `auth_interceptor_test`: header attached; `skipAuth` untouched; proactive refresh before send;
  401 → one refresh → one retry → success; second 401 → `UnauthorizedException`; refresh false →
  `UnauthorizedException` without retry; token changed meanwhile → retry without refresh; **three
  concurrent 401s with a real `SecureSessionService` and a delayed fake `AuthTokenApi` → exactly one
  `refresh` call and three successful retries**.
- `retry_interceptor_test`: GET retried on 503, 429, timeouts and connection errors up to 3 times
  then fails; backoff values from an injected `Random` and recorded delays; `Retry-After` honoured
  and capped; POST without key never retried; POST with `Idempotency-Key` retried; 400/401/404 not
  retried; pinning failure not retried.
- `auth_token_api_test`: request paths and bodies, `skipAuth`, parse with injected clock,
  malformed response → `UnknownException`, 401 → `UnauthorizedException`.
- `secure_storage_service_test` (mocktail `FlutterSecureStorage`): storage keys; read failure →
  null; write/delete failure → `UnknownException`; `wipe` deletes every `SecureKey` even when one
  delete fails; `defaultStorage` uses `first_unlock_this_device`.
- `session_service_test`: Sprint 0 tests plus `AuthTokens.fromJson` (valid, each missing/wrong
  field, `expiresIn <= 0`) and `toString` without the tokens.
- `secure_session_service_test`: restore (full, empty, no refresh token with stale keys deleted,
  unreadable expiry); `signIn` persists and emits; `accessTokenExpiresWithin` with an injected
  clock; single-flight refresh (`Completer`); rotation persisted; rejection (401 and 403) wipes,
  emits `expired`, returns false; offline/5xx keeps the session; signed-out refresh makes no call;
  `signOut` calls logout (and logout-all), wipes even when logout throws, emits `signedOut`;
  `applyServerState` and its reset; no token in any `RecordingLogger`-style capture (use a private
  recording fake).

### device

- `app_check_service_test`: disabled service; activate success → `active` and debug flag passed
  through; activate throws → `failed`, token null; `getToken` throws → null; slow token → null
  after 5 s (`fake_async`); token never logged.
- `rasp_service_test`: `isConfiguredFor` matrix (Android/iOS/other; missing mail, bad hash, short
  hash, empty list, missing team id); not configured → gateway untouched, `notConfigured`;
  configured → `attachListener` before `start`, `running`, `TalsecConfig` fields (package name,
  hashes, isProd, no killOnBypass); every mapped callback → its signal; ignored callbacks → nothing;
  duplicates emitted and reported once; `isCompromised` true only for `compromisingSignals`; gateway
  throws → `failed`; `NoopRaspService`; `LoggingSecurityEventReporter` logs the signal name only.
- `screen_protection_service_test` (mock method channel via
  `TestDefaultBinaryMessengerBinding`): first acquire → `setSecure {enabled: true}`, nested
  acquire → no call, release to zero → `{enabled: false}`, extra release ignored, iOS → no calls,
  `PlatformException` swallowed.
- `screen_protected_test` and `screen_protection_middleware_test`: acquire on mount, release on
  pop/dispose, using `GetMaterialApp` with a page carrying the middleware and a fake service.
- `biometric_service_test` (mocktail `LocalAuthentication`): availability (true, false, throws);
  every `LocalAuthExceptionCode` mapping; true/false results; translated reason passed;
  `biometricOnly: false`.
- `app_lock_service_test`: cold-start lock only when enabled + authenticated + available; paused →
  resumed before and after the timeout (injected clock); `inactive` alone never locks; stored
  timeout honoured; unlock success/unavailable clears, cancelled/lockedOut keeps; concurrent
  unlock shares one prompt; signedOut/expired events clear the lock; `setEnabled(false)` persists
  and unlocks; `dispose` cancels subscriptions.
- `app_lock_view_model_test`: busy flag, error key per result.
- `app_lock_view_test`: unlocked → only child; locked → title, message, unlock button, child
  excluded from semantics and pointer; tap → `unlock`; error text; button at least 44 px tall;
  no overflow at `TextScaler.linear(2)` on 390 × 844.
- `privacy_cover_test`: enabled → cover on `inactive`/`paused`, gone on `resumed`
  (`tester.binding.handleAppLifecycleStateChanged`); disabled → never; default follows
  `debugDefaultTargetPlatformOverride`.

### data

- `redactor_test`: each free-text rule; Indian (`+91 98765 43210`) and US formats; JSON and
  query-string key forms; nested maps and lists; camelCase / snake_case / kebab-case keys;
  survivors (tickers, prices, ISO timestamps, paths, status codes).
- `logger_test`: level filtering; release default is warning (inject `minLevel`); messages and
  error text redacted; stack trace only at debug; `SilentLogger` does nothing.
- `log_interceptor_test`: request/response/error lines; query values masked except the allow-list;
  given requests carrying an `Authorization` header, an email body and an App Check header, no
  recorded line contains any of those values.
- `fixture_loader_test` with `DiskAssetBundle`: loads JSON, missing file, malformed JSON.
- `mock_routes_test`: every route's regex matches its example path and rejects near misses
  (trailing slash, lowercase ticker, extra segment); every fixture referenced exists on disk and
  every JSON file under `assets/mocks` is referenced.
- `mock_api_interceptor_test`: each route through a real `Dio` + interceptor (no network): status
  and body; ticker substitution; candles `range` substitution; cursor paging; 204 routes; unknown
  route and unknown ticker → 404 `DioException`; latency through the injected delay.
- `fixtures_contract_test`: every schema field and type in 4.3.5; price invariants; candle
  invariants; arithmetic of positions and orders; `SAMPLE-` / `[Sample] ` prefixes; emails only at
  `example.com`; no phone-like numbers (use the `Redactor` phone regex); rules, resolution sources and
  attribution text start with their `[Sample ...]` / `[TODO: ...]` markers.

### integrator

- `env_test`: existing tests plus the new fields per flavour; pinning hosts equal
  `apiBaseUrl.host`; dev pinning disabled; staging/prod pins empty until provided (the test names
  the TODO); `rasp.androidPackageName` matches each flavour's Android application id;
  `appLockTimeout` 5 minutes.
- `firebase_startup_test`: iOS and other platforms → false with no init call; Android success →
  true; Android throws → false and one warning.
- `app_services_test`: `DefaultAppStartup` with a fake `FirebaseStartup` (false) and
  `FlutterSecureStorage.setMockInitialValues({})` completes under `flutter test`, App Check is
  `DisabledAppCheckService`, RASP `notConfigured`, session signed out; with Firebase true →
  `FirebaseAppCheckService` (activation failure tolerated).
- `session_expiry_listener_test`: expired → `offAllNamed(Routes.welcome)`; other events ignored.
- `bootstrap_test`: each flavour boots with a fake `AppStartup`; flavour mismatch tests unchanged.
- `initial_binding_test`: every type of 4.4.4 registered, permanent, same instance for
  `SessionService` and `SessionManager`.
- `app_test`: existing navigation tests unchanged; locked fake → lock view covers the route;
  `PrivacyCover` present.
- `app_pages_test`: `ScreenProtectionMiddleware` on exactly the three pages.
- `en_us_test`: new keys present; every `BiometricReason.messageKey` exists.

## 6. Translation keys (integrator adds in Phase 0; builders reference them)

| Key | English |
| --- | --- |
| `app_lock.failed` | We couldn't confirm it's you. Try again. |
| `app_lock.icon_label` | App locked |
| `app_lock.locked_out` | Too many attempts. Unlock your device first, then try again. |
| `app_lock.message` | For your security, unlock to continue. |
| `app_lock.title` | Foresight is locked |
| `app_lock.unlock` | Unlock |
| `biometric.reason.sensitive_action` | Confirm it's you to continue. |
| `biometric.reason.unlock_app` | Unlock Foresight |

`ios/Runner/Info.plist`: `NSFaceIDUsageDescription` = `Foresight uses Face ID to unlock the app.`

## 7. Gate

- Phase 1, per builder: format check on own files, `flutter analyze` with no issue in own files,
  own tests green. Do not run the full suite while others are still writing.
- Phase 2, integrator: `tool/check.sh` (full) must exit 0. It runs: `flutter pub get
  --enforce-lockfile`, `dart format --set-exit-if-changed lib test`, `flutter analyze`, `flutter
  test --coverage`, `ruby tool/ios_flavors.rb --check`, `flutter build apk --debug --flavor dev`,
  `flutter build ios --simulator --debug --flavor dev`, osv-scanner if installed, `pub outdated`
  report. Also run `flutter build apk --debug --flavor staging -t lib/main_staging.dart` and the
  prod equivalent once (Google Services per flavour). Paste the last line of `tool/check.sh` and
  the line coverage of `lib/core/network`, `lib/core/security`, `lib/core/services` and
  `lib/data` (from `coverage/lcov.info`) into the final report.
- Manual (not part of the gate, the user runs it later on a device): App Check debug token,
  FLAG_SECURE on the trade sheet, app lock after 5 minutes.

## 8. Out of scope for Sprint 1

Connectivity banner and offline cache (Sprint 3), WebSocket client (Sprint 3, reuses
`CertificatePinner.createHttpClient`), domain models/DTOs/repositories (Sprints 2–5), the RASP
warning UI (Sprint 2) and Pro-purchase blocking (Sprint 5), crash reporting and error hooks,
analytics, push, iOS Firebase, release signing, R8/obfuscation (Sprint 7), `/config` polling into
`FeatureFlagService`.

## 9. Open questions (for the product owner) and risks

- **Q1 RASP configuration.** freeRASP needs a `watcherMail` (receives Talsec's security reports),
  the SHA-256 of every Android signing certificate (each developer's debug keystore and the Play
  App Signing key) and, later, the Apple Team ID. Its free tier sends threat telemetry to Talsec
  under a fair-usage policy, which belongs in the privacy policy and the Data safety form. Until
  these are provided and accepted, RASP is built and tested but reports `notConfigured` at runtime.
- **Q2 Security event endpoint.** Build spec section 9 says "report the event to the backend",
  but section 7 has no endpoint. `LoggingSecurityEventReporter` only logs until one is added.
- **Q3 Error envelope.** The app assumes `{"error": {"code", "fields"}}` with codes
  `region_not_allowed` and `integrity_check_failed`. The backend team must confirm.
- **Q4 App Check registration.** Debug tokens for the dev/staging debug builds and Play Integrity
  registration (release SHA-256) are console steps for the product owner; backend enforcement
  waits for the backend.
- **Q5 iOS reinstall.** The Keychain survives an app uninstall, so a reinstalled iOS app would
  restore the old session. Fix in Sprint 2 with a first-run marker outside the Keychain.
- **Q6 Pins.** Primary and backup SPKI pins for staging and prod once the hosts exist.
- **R1** freerasp applies the Kotlin Gradle Plugin; Flutter warns that a future version will
  refuse to build. Re-check before any Flutter upgrade; `RaspService` lets us swap the
  implementation (another package or a platform channel) without touching callers.
- **R2** freerasp's Dart side calls `exit(127)` if its native side sends an unknown event, and its
  Android binaries come from Talsec's Maven repository (a build-time availability dependency).
- **R3** Fixtures are excluded from plain `flutter test`; any test that needs one must use
  `DiskAssetBundle`.

## 10. Probe log (throwaway copy, real project untouched)

Probe folder: `/private/tmp/claude-501/s/742737326353/scratchpad/s1_probe` (rsync of the project
without `build/`, `.dart_tool/`, `.git`). All commands ran there.

| # | Command | Exit | Result |
| --- | --- | --- | --- |
| 1 | `flutter pub get` | 0 | baseline |
| 2 | `flutter pub add dio flutter_secure_storage firebase_core firebase_app_check local_auth freerasp` | 0 | dio 5.11.1, flutter_secure_storage 11.2.0, firebase_core 5.2.0, firebase_app_check 0.5.2, local_auth 3.0.3, freerasp 9.1.0 |
| 3 | `flutter pub add crypto` | 0 | 3.0.8 |
| 4 | `flutter pub outdated --no-transitive` | 0 | direct dependencies all up to date |
| 5 | `flutter analyze` (API probe file using every package API above) | 1, then 0 | first run: 3 style infos in the probe file; fixed, no issues |
| 6 | `flutter test test/probe` (Dart SPKI pinning against a local TLS server) | 1, 1, 0 | runs 1–2 failed on macOS trust evaluation of the self-signed leaf (validity > 398 days); with the test-only `onBadCertificate` hook: SPKI pin equals openssl's, matching pin succeeds, non-matching pin rejected with 0 requests reaching the server |
| 7 | `flutter build apk --debug --flavor dev -t lib/main_dev.dart` (Google Services plugin 4.4.4, FlutterFragmentActivity + FLAG_SECURE channel, AppCompat themes) | 0 | built in 101 s; KGP warning for freerasp; `project_id` resolved to `foresight-tn-dev`; merged `minSdkVersion` 24 |
| 8 | `./gradlew :app:processStagingDebugGoogleServices :app:processProdDebugGoogleServices :app:processProdReleaseGoogleServices` | 0 | `foresight-tn-staging`, `foresight-tn-prod` resolved |
| 9 | `flutter build ios --simulator --debug --flavor dev -t lib/main_dev.dart` | 0 | Swift Package Manager fetched the Firebase iOS SDK; `Package.resolved` files created |
| 10 | `/usr/bin/ruby tool/ios_flavors.rb --check` | 0 | still up to date after the iOS build |
| 11 | `flutter pub add uuid dev:fake_async` | 0 | uuid 4.7.0, fake_async 1.3.3 |
| 12 | `flutter analyze` (whole probe) | 0 | no issues |
| 13 | `flutter test` (whole probe: 236 Sprint 0 tests + 3 probe tests) | 0 | all passed |
| 14 | `dart format --output=none --set-exit-if-changed lib test` | 0 | |
| 15 | `flutter build apk --debug --flavor dev` / `--flavor staging` with a `flavors: [dev]` asset | 0 / 0 | asset present in the dev APK (1 entry), absent from the staging APK (0) |
| 16 | `flutter test test/probe/asset_probe_test.dart` (rootBundle on a flavoured asset) | 1 | plain `flutter test` does not bundle flavoured assets |
| 17 | `flutter test --flavor dev test/probe/asset_probe_test.dart` | 0 | with a flavour it does |
| 18 | `flutter analyze` with the ten contract files of section 3 | 1, then 0 | first run: 3 infos (`no_runtimetype_tostring`, 2 × `unnecessary_const_in_enum_constructor`); fixed in the published version |
| 19 | `flutter test` with the contract files in place | 0 | 236 Sprint 0 tests still pass (the new `session_service.dart` keeps `FakeSessionService` compatible) |
| 20 | `flutter analyze` after the final `AppLockService.unlock` signature | 0 | no issues |

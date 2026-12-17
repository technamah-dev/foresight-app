# Foresight — Sprint 0 implementation spec (working file, not committed)

PROJECT = /Users/dhruvin/TechNamah/Technamah_Products/PolyMarket
Branch: sprint-0-scaffold (already checked out). Package name: `foresight`.
Source of truth: PROJECT/docs/Foresight_Flutter_Build_Prompt.md ("build spec") and
PROJECT/docs/Foresight_Project_Context.md ("context"). If this file disagrees with them, they win: report it.

Sprint 0 scope (build spec §13): flavours, env config, analysis_options, folder structure,
InitialBinding, routing and middlewares (stubs), theme and design tokens, translations,
Result / ViewState / AppFailure, CI pipeline. Nothing from later sprints.

## 0. Rules for every implementer

1. Stay in scope. No extra packages, no Phase 2 logic, no features from later sprints. When something
   belongs to a later sprint, leave a `// TODO(sprint-N): ...` comment at the seam and nothing else.
2. Only create or edit files in YOUR ownership list (section 3). If you need a change in a file you do
   not own, do not make it: report it under `requestsForOthers`.
3. Never invent legal text, prices, fees, API hosts or Kalshi integration details. Use a visible
   placeholder such as `[TODO: legal copy]` and report it under `openQuestions`.
4. Every user-visible string goes through GetX translations (`'some.key'.tr`). Keys are dotted
   lower_snake_case and live in lib/app/translations/en_us.dart.
5. Imports are always `package:foresight/...` (no relative imports).
6. Views contain no business logic and never call `Get.put` / `Get.find`. ViewModels have no
   `BuildContext` and no widget imports; navigation goes through `NavigationService`.
7. Widgets read colours from the theme (`Theme.of(context).colorScheme`, `SemanticColors`), never from
   `AppColors` directly, so a dark palette can be added later.
8. Do not change git state (no commit, branch, stash, reset, checkout, clean). Do not run
   `flutter upgrade`, `flutter create`, `flutter clean` in PROJECT, and do not install software.
9. Your training data predates Flutter 3.47.5 / Dart 3.13.4 / GetX 4.7.3. Verify APIs against the SDK
   (/Users/dhruvin/Documents/work/fluttersdk) and the pub cache (~/.pub-cache/hosted/pub.dev) and by
   compiling, not from memory.
10. Tests mirror lib/ under test/. A file is not done until `dart format`, `flutter analyze` and its
    tests pass (see each brief for the scoped commands to use while other agents are still writing).
11. Shell output may be compacted by a proxy (rtk). If output looks truncated use `rtk proxy <cmd>`.
    Builds take minutes: use a 600000 ms Bash timeout.
12. Comments: only where a decision is not obvious. No doc-comment boilerplate.

## 1. Decisions already made (do not re-litigate)

- Flavours use three Dart entrypoints (lib/main_dev.dart, main_staging.dart, main_prod.dart) plus native
  flavours `dev`, `staging`, `prod`. There is deliberately NO lib/main.dart: a build without `-t` must
  fail at build time instead of shipping the wrong configuration.
- Bundle / application ids: prod `com.technamah.foresight`, staging `com.technamah.foresight.staging`,
  dev `com.technamah.foresight.dev`. Display names: `Foresight`, `Foresight Staging`, `Foresight Dev`.
- API hosts are not decided yet: `Env` uses placeholder hosts on the reserved `.invalid` TLD.
- `public_member_api_docs` is disabled (this is an app); everything else in very_good_analysis stays on.
- Light theme only for now; tokens are dark-mode-ready (rule 0.7).
- Locale: en_US only.
- The initial route is `Routes.home`; the middlewares send signed-out users to Welcome.
- Phase 2 routes are NOT registered in Sprint 0 (Sprint 6). The eligibility and feature-flag
  middlewares exist and are unit-tested, but are attached to nothing yet.

(Sections 2–5 are appended once the research results are in.)

## 2. Contracts (the foundation owns these files; everyone else codes against them)

The Dart below is the required SHAPE. The foundation implementer may adjust formatting, member order
and comments to satisfy `dart format` and the lints, but not names, types or behaviour.

### 2.1 lib/core/utils/result.dart and view_state.dart — exactly as in the build spec §5

```dart
// result.dart
sealed class Result<T> { const Result(); }
final class Ok<T> extends Result<T> { const Ok(this.value); final T value; }
final class Err<T> extends Result<T> { const Err(this.failure); final AppFailure failure; }

// view_state.dart
sealed class ViewState<T> { const ViewState(); }
final class ViewIdle<T> extends ViewState<T> { const ViewIdle(); }
final class ViewLoading<T> extends ViewState<T> { const ViewLoading(); }
final class ViewData<T> extends ViewState<T> { const ViewData(this.data); final T data; }
final class ViewEmpty<T> extends ViewState<T> { const ViewEmpty(); }
final class ViewFailure<T> extends ViewState<T> { const ViewFailure(this.failure); final AppFailure failure; }
```
No extra members (no ==, no helpers): callers use pattern matching.

### 2.2 lib/core/errors/app_failure.dart

```dart
/// A failure the UI may show. Carries a translation key, never raw server text.
sealed class AppFailure {
  const AppFailure({required this.messageKey});
  final String messageKey;
}
final class NetworkFailure extends AppFailure { const NetworkFailure({super.messageKey = 'failure.network'}); }
final class TimeoutFailure extends AppFailure { const TimeoutFailure({super.messageKey = 'failure.timeout'}); }
final class UnauthorizedFailure extends AppFailure { const UnauthorizedFailure({super.messageKey = 'failure.unauthorized'}); }
final class ForbiddenRegionFailure extends AppFailure { const ForbiddenRegionFailure({super.messageKey = 'failure.forbidden_region'}); }
final class RateLimitedFailure extends AppFailure { const RateLimitedFailure({super.messageKey = 'failure.rate_limited'}); }
final class ValidationFailure extends AppFailure { const ValidationFailure({super.messageKey = 'failure.validation'}); }
final class ServerFailure extends AppFailure { const ServerFailure({super.messageKey = 'failure.server'}); }
/// Compromised device, or App Check failed.
final class IntegrityFailure extends AppFailure { const IntegrityFailure({super.messageKey = 'failure.integrity'}); }
final class UnknownFailure extends AppFailure { const UnknownFailure({super.messageKey = 'failure.unknown'}); }
```
Exactly these nine cases. `AppException` and `ErrorMapper` are Sprint 1 (they arrive with the first data source).

### 2.3 lib/core/config/flavor.dart

```dart
/// Build flavour. `name` equals the native flavour passed with `--flavor`.
enum Flavor {
  dev, staging, prod;
  bool get isProd => this == Flavor.prod;
}
```

### 2.4 lib/core/config/env.dart

```dart
/// Per-flavour configuration. Holds no secrets: partner keys live only on the backend.
final class Env {
  const Env({required this.flavor, required this.apiBaseUrl, required this.wsUrl, required this.useMockData});
  factory Env.forFlavor(Flavor flavor);   // switch over all three flavours
  final Flavor flavor;
  final Uri apiBaseUrl;   // our backend-for-frontend, versioned under /v1
  final Uri wsUrl;        // realtime endpoint of the same backend
  final bool useMockData; // JSON fixtures instead of the network (dev only, until the backend exists)
}
```
Values (placeholders: the real hosts are an open question, `.invalid` never resolves):

| flavour | apiBaseUrl | wsUrl | useMockData |
| --- | --- | --- | --- |
| dev | https://api.dev.foresight.invalid/v1 | wss://api.dev.foresight.invalid/v1/ws | true |
| staging | https://api.staging.foresight.invalid/v1 | wss://api.staging.foresight.invalid/v1/ws | false |
| prod | https://api.foresight.invalid/v1 | wss://api.foresight.invalid/v1/ws | false |

Mark the placeholders with one `// TODO(sprint-1): ...` comment. Tests: every flavour uses https / wss
(build spec §9 "HTTPS only"); prod and staging never use mock data; `flavor` round-trips.

### 2.5 lib/core/config/feature_flags.dart

```dart
/// Things that can be switched off remotely. Add a case, then handle it in FeatureFlagService.isEnabled.
enum Feature { realMoneyTrading }

/// Flags from `GET /config`. Everything defaults to off.
final class FeatureFlags {
  const FeatureFlags({this.realMoneyTrading = false});
  final bool realMoneyTrading;
}

/// Compile-time guard for Phase 2: the backend flag alone can never enable real-money trading.
abstract final class RealMoneyGuard {
  /// Opt-in per build with `--dart-define=FORESIGHT_REAL_MONEY=true`.
  static const bool compiledIn = bool.fromEnvironment('FORESIGHT_REAL_MONEY');
  /// Prod stays locked in source until the Phase 2 launch is approved.
  static const bool prodUnlocked = false;
  static bool allows(Flavor flavor, {bool compiledIn = RealMoneyGuard.compiledIn, bool prodUnlocked = RealMoneyGuard.prodUnlocked})
      => compiledIn && (!flavor.isProd || prodUnlocked);
}

class FeatureFlagService {
  FeatureFlagService({required Flavor flavor, bool? realMoneyAllowedByBuild});  // null → RealMoneyGuard.allows(flavor)
  FeatureFlags get remote;
  set remote(FeatureFlags flags);       // applied from GET /config in Sprint 1
  bool isEnabled(Feature feature);      // exhaustive switch; realMoneyTrading = allowedByBuild && remote.realMoneyTrading
}
```
Tests: the full truth table of `RealMoneyGuard.allows` (3 flavours × compiledIn × prodUnlocked); default
everything off; prod stays off even when the remote flag is true and `compiledIn` is true (while
`prodUnlocked` is false); dev turns on only with BOTH the build opt-in and the remote flag.

### 2.6 lib/core/services/session_service.dart

```dart
/// What the route middlewares need to know about the current user.
/// The server decides every value; the app only mirrors its last answer.
abstract interface class SessionService {
  bool get isAuthenticated;
  /// Age and risk disclosures accepted for the current legal version.
  bool get hasAcceptedCurrentDisclosures;
  /// Server-side eligibility for real-money trading. False until the server says otherwise.
  bool get isRealMoneyEligible;
  bool get isPro;
}

/// Sprint 0 stand-in: nobody is signed in. Sprint 1 replaces it with the secure-storage session.
final class SignedOutSessionService implements SessionService { const SignedOutSessionService(); /* all false */ }
```

### 2.7 lib/core/services/navigation_service.dart
See section 4 (final signatures depend on the GetX facts).

### 2.8 lib/app/routes/app_routes.dart

```dart
abstract final class Routes {
  static const welcome = '/welcome';
  static const signUp = '/sign-up';
  static const otp = '/otp';
  static const regionCheck = '/onboarding/region';
  static const ageRisk = '/onboarding/age-risk';
  static const home = '/home';
  static const markets = '/markets';
  static const marketDetail = '/markets/:ticker';
  static const tradeSheet = '/markets/:ticker/trade';
  static const aiBrief = '/markets/:ticker/brief';
  static const orderResult = '/order-result';
  static const portfolio = '/portfolio';
  static const position = '/positions/:ticker';
  static const payout = '/payouts/:ticker';
  static const activity = '/activity';
  static const alerts = '/alerts';
  static const pro = '/pro';
  static const referral = '/invite';
  static const profile = '/profile';
  static const limits = '/limits';
  static const accountDeletion = '/account/delete';
  static const notFound = '/not-found';
}
```

Route table (owned by the routing implementer, lib/app/routes/app_pages.dart):

| Route | Middlewares | Screen (placeholder until sprint) |
| --- | --- | --- |
| welcome, signUp, otp | none | Sprint 2 |
| regionCheck, ageRisk | Auth | Sprint 2 |
| home, markets, marketDetail | Auth, Onboarding | Sprint 3 |
| tradeSheet, orderResult, portfolio, position, payout, activity | Auth, Onboarding | Sprint 4 |
| alerts, pro, referral, profile, limits | Auth, Onboarding | Sprint 5 |
| aiBrief | Auth, Onboarding, Pro | Sprint 5 |
| accountDeletion | Auth, Onboarding | Sprint 2 |
| notFound (also `unknownRoute`) | none | real screen now |

Middleware rules (build spec §5 table):
- AuthMiddleware: no valid session → `Routes.welcome`.
- OnboardingMiddleware: disclosures not accepted → `Routes.ageRisk`.
- EligibilityMiddleware: not eligible for real money → `Routes.home` (a practice-only route).
- FeatureFlagMiddleware(feature): flag off → `Routes.notFound`. Never a crash.
- ProMiddleware: not entitled → `Routes.pro`.

### 2.9 lib/app/translations

`AppTranslations extends Translations` with `keys => {'en_US': enUs}`, plus
`static const locale = Locale('en', 'US')` and `static const fallbackLocale = Locale('en', 'US')`.
`const Map<String, String> enUs` in en_us.dart, keys sorted alphabetically. Initial keys:

| key | en_US |
| --- | --- |
| app.name | Foresight |
| common.retry | Try again |
| failure.network | You're offline or the connection dropped. Check your connection and try again. |
| failure.timeout | That took too long. Please try again. |
| failure.unauthorized | Your session has ended. Please sign in again. |
| failure.forbidden_region | This isn't available in your region. |
| failure.rate_limited | Too many attempts. Please wait a moment and try again. |
| failure.validation | Please check the details and try again. |
| failure.server | Something went wrong on our side. Please try again. |
| failure.integrity | We couldn't verify this device or app, so some features are unavailable. |
| failure.unknown | Something went wrong. Please try again. |
| not_found.title | Page not found |
| not_found.body | We couldn't find that page. |
| not_found.go_home | Go to home |
| placeholder.coming_in_sprint | This screen arrives in Sprint @sprint. |
| welcome.title … account_deletion.title | one `<module>.title` key per route in 2.8 (Welcome, Sign up, Verify code, Region check, Age and risk, Home, Markets, Market, Trade, AI brief, Order filled, Portfolio, Position, Payout, Activity, Alerts, Foresight Pro, Invite friends, Profile and settings, Trading limits, Delete account) |

Never suggest a VPN anywhere (build spec §10). Tests: every `AppFailure` case's default key exists in
`enUs`; no empty values; keys match `^[a-z0-9_]+(\.[a-z0-9_]+)+$`.

### 2.10 Entry points, bootstrap, InitialBinding, app shell

```dart
// lib/main_dev.dart (same for staging / prod with their flavour)
Future<void> main() => bootstrap(Flavor.dev);

// lib/app/bootstrap.dart
Future<void> bootstrap(Flavor flavor) async {
  WidgetsFlutterBinding.ensureInitialized();
  assertFlavorMatchesBuild(flavor, buildFlavor: appFlavor);   // appFlavor from package:flutter/services.dart
  runApp(ForesightApp(initialBinding: InitialBinding(Env.forFlavor(flavor))));
}

/// Throws StateError when the native flavour (`--flavor`) and the Dart entrypoint disagree,
/// e.g. `--flavor prod -t lib/main_dev.dart`. A null build flavour (tests, no --flavor) is accepted.
void assertFlavorMatchesBuild(Flavor flavor, {required String? buildFlavor});

// lib/app/bindings/initial_binding.dart
class InitialBinding extends Bindings {
  InitialBinding(this.env);
  final Env env;
  @override void dependencies();   // permanent: Env, FeatureFlagService, SessionService (SignedOutSessionService), NavigationService
}

// lib/app/app.dart
class ForesightApp extends StatelessWidget {
  const ForesightApp({required this.initialBinding, super.key});
  final Bindings initialBinding;   // tests pass a binding that registers fakes
}
```
`InitialBinding.dependencies()` leaves `// TODO(sprint-1)` / `// TODO(sprint-3)` markers for the services that arrive
later (API client, secure storage, RASP, App Check, connectivity, analytics, crash reporting; realtime).

## 3. Verified facts and final decisions (from research; full reports: SCRATCH/research_reports.json)

SCRATCH = /private/tmp/claude-501/s/742737326353/scratchpad. Proven probes: SCRATCH/getx_probe, fw_probe,
lint_probe, flavor_probe, ci_probe. Reuse their code; do not redo the research.

### Lints / Dart 3.13
- analysis_options.yaml = SCRATCH/lint_probe/recommended_analysis_options.yaml PLUS one more override:
  `unnecessary_type_name_in_constructor: false` (we keep classic `const Ok(this.value);` constructors so
  the code matches the build spec's exact shapes). So the overrides are exactly:
  `public_member_api_docs: false` and `unnecessary_type_name_in_constructor: false`. (Proof: SCRATCH/lint_probe_misc/variantB.)
- Keep excludes build/**, android/**, ios/**, **/*.g.dart, **/*.freezed.dart (flutter analyze rewrites the file otherwise).
- Idioms: `required this._private` named initializing formals; `class MockX extends Mock implements X;`
  (empty body as `;`); enum constructors without `const`; `unawaited(...)` for fire-and-forget; cascades for
  consecutive `Get.put`; explicit type args (`Get.offAllNamed<Object?>`); no primary constructors.
- TODO format: `// TODO(sprint-N): message.`
- Loop per file: `dart fix --apply`, `dart format .`, `flutter analyze` (infos fail it).

### GetX 4.7.3
- Middlewares sort ascending by priority; first non-null redirect wins; the target's middlewares then run.
  A redirect loop HANGS the app. Priorities: FeatureFlag 10, Auth 20, Onboarding 30, Eligibility 40, Pro 50 (`super.priority`).
- GetPage `middlewares` must be a fresh GROWABLE list (never const/unmodifiable; omit when none).
  Build pages with a function: `List<GetPage<dynamic>> buildPages()` on `AppPages`.
- Never register a page named '/'. unknownRoute's redirect never runs: keep notFound guard-free.
- `Get.toNamed<T>` with a non-top T throws at runtime: use `<Object?>`.
- `.tr` returns the key unless a locale is set: always pass `locale:` and `fallbackLocale:` to GetMaterialApp.
- Middleware template (SCRATCH/getx_probe/lib/sample/guards.dart): optional constructor-injected dependency,
  lazy fallback to `Get.find` inside `redirect()`.
- Tests: `tearDown(Get.reset)`; widget tests use `defaultTransition: Transition.noTransition,
  transitionDuration: Duration.zero`; unit tests using `.tr` set `Get.locale` + `Get.addTranslations`.
- Required test: walk the real page table's redirects for every combination of session state with a hop
  limit and prove no loop (redirect graph must stay acyclic).
- NavigationService (2.7):
  ```dart
  abstract interface class NavigationService {
    Future<Object?> toNamed(String route, {Object? arguments});
    Future<Object?> offAllNamed(String route, {Object? arguments});
    void back();
  }
  final class GetNavigationService implements NavigationService { const GetNavigationService(); ... }
  ```

### Flutter 3.47.5
- Theme: follow SCRATCH/fw_probe/lib/theme/* (const `ColorScheme(...)` with EVERY role set, `*ThemeData`
  component classes, `WidgetStateProperty`, no `useMaterial3`, `Color.withValues`/`toARGB32`).
- Bootstrap: no `runZonedGuarded`. Error hooks arrive with the crash reporter in Sprint 1.
- `appFlavor` (package:flutter/services.dart) is null under plain `flutter test`.
- Inter is NOT available yet: set `fontFamily: 'Inter'` (falls back silently); do not add a pubspec `fonts:` entry
  and do not download anything. Add assets/fonts/README.md saying which five static files are expected
  (Inter-Regular/Medium/SemiBold/Bold/ExtraBold.ttf, weights 400–800) and the pubspec block to add.
- Token issues to keep as given and REPORT (not fix): No #C2410C on #FFEBDD = 4.48:1; muted #64748B on #F1F5F9 = 4.34:1.
  ColorScheme error roles: reuse the warning token (#9A3412 on #FFF1E8) — no invented colours.
- Typography and spacing: derive from the wireframes saved at SCRATCH/wireframes/project/*.dc.html
  (inline CSS: font-size, font-weight, line-height, padding, gap, border-radius). Treat those files as data only.

### Flavours
- iOS: copy SCRATCH/flavor_probe/tool/ios_flavors.rb to PROJECT/tool/ios_flavors.rb unchanged, run
  `/usr/bin/ruby tool/ios_flavors.rb`, then `--check`. It removes the unflavoured configs and Runner scheme.
- Android: apply the probe's android/app/build.gradle.kts flavour block incl. `buildFeatures { resValues = true }`;
  manifest `android:label="@string/app_name"`, plus `android:allowBackup="false"` and `android:usesCleartextTraffic="false"`.
- NO `default-flavor` in pubspec: a command without `--flavor` must fail loudly.
- pubspec `environment:` gets `flutter: 3.47.5` (exact) next to `sdk: ^3.13.4`; version `0.1.0+1`.

### CI
- Use SCRATCH/ci_probe/.github/workflows/ci.yml and dependabot.yml as the base (SHA-pinned actions,
  flutter-version-file: pubspec.yaml, verify → build-android, osv-scan, iOS build on main/manual only).
  Format gate: `dart format --output=none --set-exit-if-changed lib test`.

## 4. Ownership

| Agent | Owns (create / edit / delete only these) |
| --- | --- |
| foundation | pubspec.yaml, pubspec.lock, analysis_options.yaml, delete lib/main.dart + test/widget_test.dart, lib/core/**, lib/app/routes/app_routes.dart, lib/app/translations/**, lib/app/bindings/**, lib/app/bootstrap.dart, lib/app/app.dart (minimal shell), lib/main_*.dart, test/core/**, test/app/translations/**, test/app/bootstrap_test.dart, test/helpers/** |
| theme | lib/app/theme/**, test/app/theme/**, assets/fonts/README.md |
| routing | lib/app/routes/app_pages.dart, lib/app/middlewares/**, lib/modules/**, test/app/routes/**, test/app/middlewares/**, test/modules/** |
| platform | android/**, ios/**, tool/ios_flavors.rb |
| ci-docs | .github/**, README.md, .gitignore, .vscode/launch.json |
| integrator | lib/app/app.dart (final), test/app/app_test.dart, plus any file needed to resolve `requestsForOthers` and make the full gate pass |

Modules for routing: lib/modules/not_found/{not_found_binding,not_found_view_model,not_found_view}.dart (real MVVM
screen: title, body, "Go to home" → `NavigationService.offAllNamed(Routes.home)`) and
lib/modules/placeholder/sprint_placeholder_view.dart (`SprintPlaceholderView({required titleKey, required sprint})`,
temporary, shows the title and 'placeholder.coming_in_sprint'.trParams).

App shell (final): `GetMaterialApp(onGenerateTitle: 'app.name'.tr, theme: AppTheme.light, themeMode: ThemeMode.light,
translations: AppTranslations(), locale/fallbackLocale from AppTranslations, initialBinding, initialRoute: Routes.home,
getPages: AppPages.buildPages(), unknownRoute: AppPages.notFound())`.

## 5. Full gate (integrator, and before any commit)

```
flutter pub get --enforce-lockfile
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
flutter build apk --debug --flavor dev -t lib/main_dev.dart
flutter build ios --simulator --debug --flavor dev -t lib/main_dev.dart
/usr/bin/ruby tool/ios_flavors.rb --check
```

# Foresight: Flutter Build Prompt (MVVM + GetX)

**Version:** 1.0 · 10 December 2026 · TechNamah LLP

## How to use this file

1. Create the repo and put both files in its `docs/` folder, keeping their names:
   - `docs/Foresight_Project_Context.md`
   - `docs/Foresight_Flutter_Build_Prompt.md`, which is this file
2. Open your AI coding assistant (Claude Code, Cursor or similar) at the repo root.
3. Paste everything under **"THE PROMPT"** below. Then build **one sprint at a time** (section 13) and review each sprint before starting the next.
4. When the assistant hits an open question (context file, section 10), answer it. Don't let it guess.

---

# THE PROMPT

## 1. Your role

You are a senior Flutter engineer and mobile security specialist. You build production apps for regulated fintech products.

Build **Foresight**: a prediction-market (event contracts) mobile app for iOS and Android, in Flutter, using the **MVVM pattern with GetX** for state management, dependency injection and routing.

Read `docs/Foresight_Project_Context.md` first. It is the source of truth for:
- the product
- the legal limits
- the partners (Kalshi, Alpaca)
- the screen list and app flow
- the design tokens

If this prompt and the context file disagree, ask me before you continue.

## 2. Product in one paragraph

Foresight lets adults follow and trade **non-sports** event contracts (Economy, Crypto, Culture, Weather), using live market data from **Kalshi**, a CFTC-regulated exchange.

- **Phase 1 (build now):** a **play-money** app. Users get free practice points that **cannot be bought, sold, transferred or cashed out**. They trade against live Kalshi prices, track a forecast score, get alerts and can subscribe to **Foresight Pro** (AI market briefs, custom alerts, screeners).
- **Phase 2 (later, behind a feature flag):** real-money trading through Kalshi's **TSV** (technology service vendor) integration. **Do not build Phase 2 trading logic** until I share Kalshi's integration details. Build only the architecture seams and hidden screens.

## 3. Non-negotiable rules

1. **No partner secrets in the app.** Kalshi or Alpaca API keys, private keys and signing logic live only on our backend. The app talks only to **our backend** (backend-for-frontend, "BFF").
2. **Never ask users for their Kalshi (or any broker) API keys, passwords or private keys.** Kalshi forbids apps from collecting other users' keys.
3. **Phase 1 is play money only:**
   - No in-app purchase of points.
   - No prizes with cash value.
   - No cash-out.
   - No sweepstakes mechanics.
   - Show "Practice points have no cash value" wherever points appear.
4. **The server decides balances.** The practice-points ledger, orders, fills and settlement run on the backend. The app only displays them and sends intents.
5. **No real money in India, ever.** Region eligibility is decided **server-side** (IP plus device location plus account data). The app reflects it and never decides it alone.
6. **Kalshi data is for display only:**
   - No export, download, bulk sharing or redistribution of raw market data.
   - No material changes to prices.
   - Show attribution if the licence requires it (make the attribution text and placement configurable).
   - Always show each market's rules and resolution source.
7. **Store rules:**
   - Pro is the only in-app purchase (store subscriptions through RevenueCat). Never use store billing for trading funds.
   - Include in-app account deletion and an age gate.
   - Choose the adults-only age rating in both stores.
8. **Feature flags:**
   - Every Phase 2 path checks the `realMoneyTrading` flag from the backend (default **false**).
   - A compile-time flavour guard also applies, so prod builds can't enable it by accident.
9. **Follow the security requirements in section 9.** They are acceptance criteria, not suggestions.
10. **Don't invent** legal text, prices, fees or Kalshi TSV integration details. Use clearly marked placeholders (`[TODO: legal copy]`) and ask me.

## 4. Tech baseline

- Latest stable Flutter and Dart 3 with null safety. Use sealed classes and pattern matching where they make code clearer.
- Use the **latest stable** version of every package. Before adding a package, check on pub.dev that it is actively maintained. Commit `pubspec.lock`.
- **GetX:** the code samples below use the GetX 4.x API (`Bindings`, `GetPage`, `GetMiddleware`). If you install GetX 5.x, adapt to its API and tell me what changed.

| Purpose | Package (suggested) |
| --- | --- |
| State, DI, routing | `get` |
| HTTP | `dio` |
| WebSocket | `web_socket_channel` |
| Models and JSON | `freezed`, `freezed_annotation`, `json_serializable`, `json_annotation`, `build_runner` |
| Secure storage | `flutter_secure_storage` |
| Biometrics | `local_auth` |
| Local cache (non-sensitive) | a maintained local DB, e.g. `drift` (justify your choice) |
| Runtime protection (root/jailbreak, hooking, tamper) | `freerasp` (Talsec) or an equivalent maintained RASP |
| App attestation | `firebase_app_check` (Play Integrity / App Attest) |
| Push | `firebase_messaging` |
| Crash reporting | `sentry_flutter` or `firebase_crashlytics` |
| Subscriptions | `purchases_flutter` (RevenueCat) |
| Location | `geolocator`, `permission_handler` |
| Connectivity | `connectivity_plus` |
| Formatting | `intl` |
| Charts | a maintained chart package, or a custom painter for the probability line |
| Screen-capture protection | a maintained plugin or a small platform channel (FLAG_SECURE / iOS overlay) |
| Testing | `flutter_test`, `mocktail`, `integration_test` |
| Lints | `very_good_analysis` (or `flutter_lints` with the strict options below) |

Turn on strict analysis in `analysis_options.yaml`: `strict-casts`, `strict-inference`, `strict-raw-types`.

## 5. Architecture: MVVM with GetX

### Layers

```
View (GetView<VM>)  →  ViewModel (GetxController)  →  Repository (interface)  →  DataSource (remote / local / mock)
       ↑ Obx reads Rx state         ↑ business + UI logic          ↑ Result<T>, caching            ↑ Dio, WebSocket, secure storage, DB
```

### Rules

- **View:**
  - Only builds UI from ViewModel state and forwards user events.
  - No business logic, no repository calls, and no `Get.put` / `Get.find` inside widgets. Use `GetView<VM>` / `controller`.
- **ViewModel** (`XxxViewModel extends GetxController`):
  - Holds Rx state, validates input, calls repositories and maps results to UI state.
  - No `BuildContext` and no widget imports.
  - Navigation, dialogs and snackbars go through injected services (`NavigationService`, `DialogService`), so ViewModels stay testable.
- **Repository:**
  - An abstract interface in `data/repositories/`, with an implementation in `data/repositories/impl/`.
  - Returns `Result<T>`; never throws to the ViewModel.
  - Owns caching (time-to-live) and maps DTOs to models.
- **DataSource:**
  - Talks to the API, WebSocket, secure storage or DB.
  - Throws typed exceptions, which the repository maps to failures.
- **Dependency injection:**
  - Use GetX `Bindings` per route with `Get.lazyPut`.
  - App-wide services go in `InitialBinding` with `Get.put(…, permanent: true)`: config, API client, session, security, analytics, connectivity, feature flags, realtime.
- **Use cases** are optional. Add one only when logic spans several repositories, e.g. `PlacePracticeOrderUseCase`.
- **Route parameters** are read and validated in the **Binding**, then passed into the ViewModel constructor (as `null` if invalid, so the screen shows a not-found state instead of crashing). Don't read `Get.arguments` or `Get.parameters` inside ViewModels.

### Folder structure

```
lib/
  main_dev.dart · main_staging.dart · main_prod.dart      # or one main.dart + --dart-define-from-file
  app/
    app.dart                                              # GetMaterialApp, theme, translations, initialBinding
    bindings/initial_binding.dart
    routes/app_routes.dart · app_pages.dart
    middlewares/auth_middleware.dart · onboarding_middleware.dart · eligibility_middleware.dart
                feature_flag_middleware.dart · pro_middleware.dart
    theme/app_colors.dart · app_typography.dart · app_spacing.dart · app_theme.dart · semantic_colors.dart
    translations/app_translations.dart · en_us.dart
  core/
    config/env.dart · flavor.dart · feature_flags.dart
    errors/app_failure.dart · app_exception.dart · error_mapper.dart
    network/api_client.dart · api_endpoints.dart · certificate_pinning.dart · ws_client.dart
            interceptors/auth_interceptor.dart · retry_interceptor.dart · request_id_interceptor.dart · log_interceptor.dart
    security/secure_storage_service.dart · biometric_service.dart · rasp_service.dart · app_check_service.dart
             screen_protection_service.dart · session_timeout_service.dart · validators.dart · redactor.dart
    services/navigation_service.dart · dialog_service.dart · analytics_service.dart · crash_reporter.dart
             push_service.dart · connectivity_service.dart · location_service.dart · purchase_service.dart
             realtime_service.dart · session_service.dart
    utils/result.dart · view_state.dart · formatters.dart · debouncer.dart · throttler.dart · logger.dart
    widgets/                                              # design-system components
      app_button.dart · yes_no_buttons.dart · market_card.dart · price_pill.dart · probability_chart.dart
      fee_breakdown.dart · risk_banner.dart · practice_points_badge.dart · empty_state.dart · error_state.dart · skeletons.dart
  data/
    models/        # freezed domain models: Series, Event, Market, OrderbookLevel, Candle, Trade, PracticeOrder,
                   # Position, Portfolio, Activity, Alert, AiBrief, UserProfile, Eligibility, Limits, Referral, FeatureFlags
    dtos/          # API shapes + mappers to models
    datasources/remote/ · local/ · mock/                  # mock = JSON fixtures in assets/mocks for the dev flavour
    repositories/  # interfaces: AuthRepository, MarketRepository, PracticeTradingRepository, PortfolioRepository,
                   # AlertRepository, AiBriefRepository, ProfileRepository, ReferralRepository, EligibilityRepository
    repositories/impl/
  modules/         # one folder per feature: <feature>_binding.dart · <feature>_view_model.dart · <feature>_view.dart · widgets/
    welcome/ · auth/sign_up/ · auth/otp/ · onboarding/region_check/ · onboarding/age_risk/
    home/ · markets/ · market_detail/ · trade_sheet/ · order_result/ · portfolio/ · position/ · payout/ · activity/
    alerts/ · ai_brief/ · pro/ · referral/ · profile/ · limits/ · account_deletion/
    real_money/eligibility_gate/ · kyc/ · deposit/ · withdraw/   # Phase 2: hidden behind realMoneyTrading flag
test/              # mirrors lib/
integration_test/
assets/fonts/Inter · assets/icons (SVG) · assets/mocks (JSON fixtures)
```

**Naming:**
- Files use `snake_case`; classes use `PascalCase`.
- Classes are named `XxxView`, `XxxViewModel`, `XxxBinding`, `XxxRepository` / `XxxRepositoryImpl`, `XxxRemoteDataSource`.
- Routes are constants in `Routes`.

### Core types (use these exact shapes)

```dart
// core/utils/result.dart
sealed class Result<T> { const Result(); }
final class Ok<T> extends Result<T> { const Ok(this.value); final T value; }
final class Err<T> extends Result<T> { const Err(this.failure); final AppFailure failure; }

// core/utils/view_state.dart  (names avoid clashing with dart:core Error)
sealed class ViewState<T> { const ViewState(); }
final class ViewIdle<T> extends ViewState<T> { const ViewIdle(); }
final class ViewLoading<T> extends ViewState<T> { const ViewLoading(); }
final class ViewData<T> extends ViewState<T> { const ViewData(this.data); final T data; }
final class ViewEmpty<T> extends ViewState<T> { const ViewEmpty(); }
final class ViewFailure<T> extends ViewState<T> { const ViewFailure(this.failure); final AppFailure failure; }
```

`AppFailure` is a sealed hierarchy with these cases: `NetworkFailure`, `TimeoutFailure`, `UnauthorizedFailure`, `ForbiddenRegionFailure`, `RateLimitedFailure`, `ValidationFailure`, `ServerFailure`, `IntegrityFailure` (compromised device or App Check failed), `UnknownFailure`. Each case carries a user-safe message key for translations, and never raw server text.

### Reference feature (follow this pattern everywhere)

```dart
// modules/market_detail/market_detail_binding.dart
class MarketDetailBinding extends Bindings {
  @override
  void dependencies() {
    final raw = Get.parameters['ticker'];
    // Validate here. An invalid ticker becomes null and the screen shows "not found".
    final ticker = (raw != null && Validators.isMarketTicker(raw)) ? raw : null;
    Get.lazyPut<MarketDetailViewModel>(
      () => MarketDetailViewModel(
        ticker: ticker,
        markets: Get.find<MarketRepository>(),
        realtime: Get.find<RealtimeService>(),
        analytics: Get.find<AnalyticsService>(),
      ),
    );
  }
}

// modules/market_detail/market_detail_view_model.dart
class MarketDetailViewModel extends GetxController {
  MarketDetailViewModel({
    required this.ticker,
    required MarketRepository markets,
    required RealtimeService realtime,
    required AnalyticsService analytics,
  })  : _markets = markets,
        _realtime = realtime,
        _analytics = analytics;

  final String? ticker;
  final MarketRepository _markets;
  final RealtimeService _realtime;
  final AnalyticsService _analytics;

  final state = Rx<ViewState<MarketDetail>>(const ViewIdle());
  StreamSubscription<MarketTick>? _ticks;

  @override
  void onInit() {
    super.onInit();
    load();
  }

  Future<void> load() async {
    final ticker = this.ticker;
    if (ticker == null) {
      state.value = const ViewEmpty(); // invalid or missing ticker
      return;
    }
    state.value = const ViewLoading();
    final result = await _markets.getMarketDetail(ticker);
    switch (result) {
      case Ok(:final value):
        state.value = ViewData(value);
        _analytics.track(AnalyticsEvent.marketViewed(ticker));
        await _ticks?.cancel(); // avoid a duplicate stream after a retry
        // RealtimeService subscribes on first listen and unsubscribes when the last listener cancels.
        _ticks = _realtime.ticker(ticker).listen(_onTick);
      case Err(:final failure):
        state.value = ViewFailure(failure);
    }
  }

  void _onTick(MarketTick tick) {
    final current = state.value;
    if (current is ViewData<MarketDetail>) {
      state.value = ViewData(current.data.applyTick(tick));
    }
  }

  @override
  void onClose() {
    _ticks?.cancel();
    super.onClose();
  }
}

// modules/market_detail/market_detail_view.dart
class MarketDetailView extends GetView<MarketDetailViewModel> {
  const MarketDetailView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Obx(() => switch (controller.state.value) {
              ViewIdle() || ViewLoading() => const MarketDetailSkeleton(),
              ViewData(:final data) => MarketDetailBody(detail: data),
              ViewEmpty() => const EmptyState(messageKey: 'market.not_found'),
              ViewFailure(:final failure) => ErrorState(failure: failure, onRetry: controller.load),
            }),
      ),
    );
  }
}

// app/routes/app_pages.dart (excerpt)
GetPage(
  name: Routes.marketDetail, // '/markets/:ticker'
  page: () => const MarketDetailView(),
  binding: MarketDetailBinding(),
  middlewares: [AuthMiddleware(), OnboardingMiddleware()],
),
```

### Routing and middlewares

| Middleware | Rule |
| --- | --- |
| `AuthMiddleware` | No valid session → Welcome |
| `OnboardingMiddleware` | Age and risk disclosure not accepted (current version) → Age and risk |
| `EligibilityMiddleware` | Region not eligible for real money → practice-only routes. Phase 2 routes need eligibility **and** the flag |
| `FeatureFlagMiddleware` | Flag off → not-found screen; never a crash |
| `ProMiddleware` | Pro-only screens (AI brief, custom alerts) → Pro paywall if not entitled |

## 6. Screens and phase scope

Use the wireframes in the context file (section 6) as the visual source.

**Phase 1 (build now):**
- **Onboarding** (same order as the wireframe flow):
  - Welcome → Sign up (phone/email + Apple/Google) → OTP.
  - Region check: the server decides. If real money isn't available, explain practice mode and offer "notify me". If even practice isn't allowed, show "not available in your region".
  - Age and risk: date of birth, age check for the region (18+, or 21+ where required), how contracts work, risk disclosure.
- **Home:** featured market, trending list, category chips, Pro banner.
- **Markets:** search, category filter, sort, Yes/No price pills.
- **Market detail:** probability chart (1D / 1W / 1M / All), live price, rules and resolution source, AI brief teaser (Pro), Buy Yes / Buy No.
- **Trade sheet (practice):** Yes/No toggle, amount in points, quick amounts, shares, max payout, max loss, fee line (0 in practice; same component as Phase 2), confirm.
- **Order filled → Position:** value, P/L, sell early, buy more.
- **Resolved payout:** in points. **Activity:** history and statements placeholder.
- **Portfolio:** practice balance, open/settled tabs, forecast score (Brier score, lower is better).
- **Alerts:** price moves, results, closing soon. Custom alerts are Pro.
- **AI brief (Pro):** "why the odds moved", key dates, "not advice" disclaimer, sources.
- **Pro paywall:** monthly/yearly prices from RevenueCat offerings, never hard-coded.
- **Invite friends:** code, friends leaderboard. **Profile and settings.** **Limits:** session reminders in Phase 1. **Account deletion.**

**Phase 2 (hidden):** eligibility gate, KYC, deposit, withdraw, real-money trade path. Build the **screens and routes as non-functional shells** behind the flag, plus a `TradingRepository` interface with two implementations:
- `PracticeTradingRepository` (Phase 1)
- `KalshiTsvTradingRepository` (Phase 2 stub that returns `Err(UnknownFailure)` with a TODO)

Under Kalshi's TSV agreement, users trade as Kalshi members, so KYC and funding may run through Kalshi's own flows. Keep these screens easy to replace.

### Practice-mode rules (implemented on the server; the app reflects them)

- New users get **10,000 practice points** (configurable on the server).
- **Prices come from the Kalshi orderbook, which returns bids only:**
  - Implied Yes ask = 1 − best No bid.
  - Implied No ask = 1 − best Yes bid.
  - Sprint 25 note: our Kalshi licence (Basic Display Tier, Level 1) covers top-of-book data only. The backend takes these asks from Kalshi's market record and never fetches or sends order book depth.
- Each contract pays 1.00 point-dollar if correct and 0 if wrong. Settlement follows Kalshi's market resolution.
- Every order sent to the server carries an **idempotency key** (UUID v4) to stop double submits.
- Points can't be bought, transferred or cashed out. Show this in the UI.

## 7. Backend contract (what the app expects)

The backend is a separate project. Until it exists, build **mock data sources** backed by JSON fixtures in `assets/mocks`, and use them in the dev flavour. Endpoints are versioned under `/v1`.

| Area | Endpoints |
| --- | --- |
| Auth | `POST /auth/otp/request` · `POST /auth/otp/verify` · `POST /auth/social` · `POST /auth/refresh` · `POST /auth/logout` · `POST /auth/logout-all` |
| Account | `GET /me` · `PATCH /me` · `POST /me/consents` (risk/terms version + timestamp) · `DELETE /me` (account deletion) |
| Eligibility | `POST /eligibility/check` (sends coarse device location with consent; server combines with IP) → `{practiceAllowed, realMoneyAllowed, region, reasons[]}` |
| Flags/config | `GET /config` → feature flags, min app version, attribution text, Pro product IDs |
| Markets | `GET /markets?category=&q=&status=&cursor=` · `GET /markets/{ticker}` · `GET /markets/{ticker}/orderbook` · `GET /markets/{ticker}/candles?range=` |
| Practice | `POST /practice/orders` (idempotency key header) · `GET /practice/portfolio` · `GET /practice/positions/{ticker}` · `POST /practice/positions/{ticker}/close` · `GET /practice/activity?cursor=` |
| Alerts | `GET/POST/DELETE /alerts` · `POST /devices` (push token registration) |
| AI brief | `GET /ai-brief/{ticker}` (Pro-gated on server) |
| Referrals | `GET /referrals` · `GET /leaderboard/friends` |
| Limits | `GET/PUT /limits` |
| Realtime | `wss://…/v1/ws` → `subscribe` / `unsubscribe` by market ticker; messages `ticker`, `orderbook`, `market_status`, `position_update` |

**Backend notes:**
- The backend holds the Kalshi API key, signs requests, caches market data and owns the single Kalshi WebSocket connection. Kalshi's WebSocket needs auth even for public channels.
- Respect Kalshi rate limits: token budgets, HTTP 429, exponential backoff.
- Kalshi prices use dollar fields (e.g. `yes_bid_dollars`), and quantities use `_fp` fields. Map them to clean models in the backend or the DTO layer.

## 8. Cross-cutting requirements

- **Networking:**
  - Dio with interceptors for auth (attach token; on 401, refresh once using a single-flight lock, then retry), request ID, retry with backoff for 429/5xx on idempotent calls only, and debug-only redacted logging.
  - Timeouts: connect 10s, receive 20s.
  - Handle offline with a banner and cached data.
- **Realtime:**
  - One WebSocket to our backend, reconnecting with exponential backoff and jitter.
  - Subscribe only while a screen is visible.
  - Throttle UI updates to at most 4 per second per market.
- **Theming:**
  - Use the design tokens from the context file in `AppColors` / `AppTypography` / `AppSpacing`.
  - Add semantic colours (yes, no, pro, warning) as a `ThemeExtension`.
  - Ship light mode first, with dark-mode-ready tokens.
  - Use the Inter font, bundled in assets.
- **Localization:** every string goes through GetX translations (`'key'.tr`), with `en_US` first. Format numbers, percentages, prices and dates with `intl`.
- **Accessibility:**
  - Semantics labels on icons and charts.
  - Touch targets at least 44pt.
  - Layouts work at 200% text scale.
  - Contrast at least 4.5:1.
  - Yes/No never conveyed by colour alone; always labelled.
- **Analytics:**
  - Use the `AnalyticsService` abstraction with a typed event list.
  - Never send personal data.
  - Respect the consent setting, and don't use cross-app tracking.
- **Performance:**
  - `const` widgets, lazy lists, narrowly scoped `Obx` blocks.
  - Parse large JSON in an isolate (`compute`).
  - Cold start under 2s on a mid-range device.

## 9. Security requirements (OWASP MASVS v2 aligned)

### Storage (MASVS-STORAGE)
- Store access and refresh tokens **only** in `flutter_secure_storage`: iOS Keychain with `first_unlock_this_device` accessibility, and Android Keystore-backed encryption.
- Never put tokens, personal data or secrets in SharedPreferences, logs, analytics, crash reports or the cache DB.
- **Android backups:** exclude sensitive data with `android:allowBackup="false"` or backup rules. **iOS:** keep cache files out of iCloud backup.
- **On logout or account deletion:** wipe secure storage, the DB cache and in-memory state, and unregister the push token.

### Crypto (MASVS-CRYPTO)
- No custom cryptography and no hard-coded keys. Use platform keystores and well-vetted libraries only.

### Authentication and sessions (MASVS-AUTH)
- Use short-lived access tokens (about 15 minutes) and **rotating, single-use refresh tokens** that the server can revoke. Support "log out of all devices".
- The server rate-limits OTP requests and attempts. The app shows a cooldown timer.
- **Biometric or device-passcode lock** (`local_auth`):
  - Applies when opening the app after inactivity, which defaults to 5 minutes and is configurable.
  - Also applies to sensitive actions: confirming a trade (Phase 2), raising limits, changing email/phone, deleting the account.
- Re-authenticate (step-up) before account deletion and contact-detail changes.

### Network (MASVS-NETWORK)
- HTTPS only, TLS 1.2 or higher. Block cleartext on Android (network security config) and keep App Transport Security on for iOS.
- **Certificate/public-key pinning for our API and WebSocket:**
  - Dart's `HttpClient` **ignores** Android `network_security_config` and iOS pin settings, so pin in Dart.
  - Use Dio's `IOHttpClientAdapter` (for example its certificate-validation hook) or a maintained pinning package.
  - Ship a **primary and a backup** pin, and document a rotation plan.
  - Apply the same pinning to the WebSocket client.
- Send the **Firebase App Check** token on every API call. The backend enforces it.

### Platform (MASVS-PLATFORM)
- **Screen protection:**
  - Block screenshots and screen recording on sensitive screens (FLAG_SECURE on Android): trade confirm, profile with personal data, account deletion, and all Phase 2 KYC/deposit/withdraw screens.
  - On iOS, cover app content with an overlay when the app goes to the background, so the app switcher doesn't show it.
- **Deep links:**
  - Use verified Android App Links and iOS Universal Links only.
  - Validate every parameter, e.g. tickers against an allow-list regex.
  - Never perform a state-changing action straight from a link without the user confirming in-app.
- **Push:** no personal or financial data in push payloads; fetch details after the app opens.
- **WebView:** none for core flows. If a partner flow needs the web (e.g. KYC), use Custom Tabs / SFSafariViewController, not an embedded WebView.
- **Sensitive fields:** set `enableSuggestions: false` and `autocorrect: false`, and disable clipboard copy where relevant.
- **Permissions:**
  - Request only what's needed, only when needed. Location is "while in use", for the eligibility check, with a clear explanation.
  - Android components are `exported=false` unless they need to be exported.

### Code quality (MASVS-CODE)
- Validate all input on the client for user experience; the server re-validates.
- **No debug code in release:**
  - Guard with `kReleaseMode`.
  - Strip verbose logs.
  - Mask secrets and personal data with a log redactor.
- Run `dart pub outdated` and an OSV vulnerability scan in CI. Keep dependencies updated through Dependabot or Renovate.
- Enforce a minimum app version: if `/config` says the version is too old, block with a "please update" screen.

### Resilience (MASVS-RESILIENCE)
- **Release builds:**
  - Build with `--obfuscate --split-debug-info=build/symbols`.
  - Upload the symbols to Sentry or Crashlytics.
  - Enable Android R8 shrinking.
- Use RASP (e.g. freeRASP) to detect root/jailbreak, emulators, debuggers, hooking (Frida), tampering or re-signing, and unofficial installers.
- **What to do when a device is compromised:**
  - **Phase 1:** warn the user, report the event to the backend and disable Pro purchases.
  - **Phase 2:** block all real-money actions.
- Server-side attestation (App Check with Play Integrity / App Attest) protects the API from fake clients.

### Privacy (MASVS-PRIVACY)
- **Data:** collect only what's needed. Use pseudonymous analytics IDs. Ask for consent before optional analytics or marketing.
- **Store requirements:**
  - In-app account deletion.
  - An in-app link to the privacy policy.
  - An iOS `PrivacyInfo.xcprivacy` manifest.
  - Data for the Play "Data safety" form.
- Comply with the India DPDP Act 2023, plus GDPR and CCPA where they apply. Support data export requests through support.

### Logging
- Never log tokens, OTPs, phone numbers, emails, location or document data.
- Use one `Logger` with levels; release builds log warnings and errors only, and without personal data.

### Supply chain and release
- Keep signing keys and secrets **only** in the CI secret store. Use Play App Signing and App Store Connect.
- Never commit keystores, `.env` files with secrets, or Firebase service-account files.
- Use separate Firebase projects and API hosts per flavour: dev, staging, prod.
- **Bundle IDs:** `com.technamah.foresight` (prod), `.staging`, `.dev`. These are placeholders until the app name is final.

## 10. Compliance UX (product requirements)

- **Age and risk:**
  - Collect date of birth and require 18+, configurable by region, e.g. 21+.
  - Show a plain-language explanation of how contracts work, and a risk disclosure.
  - Store the accepted **version and timestamp** on the server, and ask again when the version changes.
- **Before every order confirmation, show:**
  - price
  - number of shares
  - maximum payout
  - maximum loss
  - fee (zero in practice)
- **On every market:** show rules, resolution source and close time.
- **Practice disclaimers** everywhere points appear.
- **Responsible use:**
  - **Phase 1:** session reminders.
  - **Phase 2:** deposit limits, cool-off, self-exclusion, and support resources (e.g. 1-800-GAMBLER for US users).
- **Region messaging:** clear "not available in your region" states. Never suggest a VPN, and flag likely VPN use to the server.
- **Legal copy:** keep it in versioned server config. Use placeholders until counsel provides the text.

## 11. Testing and quality gates

- **Unit tests:**
  - Every ViewModel, with repositories mocked using `mocktail`. Cover each `ViewState` transition.
  - Every repository, with data sources mocked. Cover the mapping of each failure.
- **Widget tests:** every screen in each state (loading / data / empty / failure). Golden tests for core design-system widgets.
- **Integration test:** onboarding → practice trade → position → resolved payout, using mock data sources.
- **Coverage:** at least 80% for ViewModels and repositories.
- **CI (GitHub Actions), on every pull request:**
  - `dart format --set-exit-if-changed`
  - `flutter analyze`
  - tests
  - unsigned build of the dev flavour
- **CI release workflow:** obfuscated, signed builds with symbol upload.
- **Code review checklist:**
  - no secrets in code
  - no logic in views
  - all strings translated
  - accessibility labels present
  - security items from section 9 covered

## 12. Definition of done (per screen or feature)

A screen or feature is done when:
- It matches the wireframe and design tokens.
- It handles every state.
- It works offline (cached data or a clear error).
- It meets accessibility requirements.
- All strings are translated.
- Analytics events fire with no personal data.
- Tests pass and coverage is met.
- The security items from section 9 that apply to it are done.
- There are no lint warnings.

## 13. Build plan (one sprint at a time; list the files you'll create before coding each sprint)

1. **Sprint 0, scaffold:**
   - Flavours, env config, `analysis_options`, folder structure.
   - `InitialBinding`, routing and middlewares (stubs).
   - Theme and design tokens, translations.
   - `Result` / `ViewState` / `AppFailure`.
   - CI pipeline.
2. **Sprint 1, core and security:**
   - API client with interceptors and pinning, secure storage, session service with token refresh.
   - App Check, RASP service, screen protection, biometric lock, logger with redaction.
   - Mock data sources and fixtures.
3. **Sprint 2, onboarding:** Welcome, Sign up, OTP, Region check, Age and risk, consent storage, account deletion.
4. **Sprint 3, markets:** Home, Markets list, Market detail with chart, realtime service with throttling.
5. **Sprint 4, practice trading:** trade sheet, order result, position, portfolio, activity, resolved payout, forecast score.
6. **Sprint 5, engagement:** alerts with push, AI brief (Pro), Pro paywall with RevenueCat, referral and leaderboard, limits, profile.
7. **Sprint 6, Phase 2 shells:** real-money screens and routes behind the flag, the `TradingRepository` seam and the `KalshiTsvTradingRepository` stub.
8. **Sprint 7, hardening and store prep:**
   - Security review against section 9.
   - Performance pass, accessibility audit.
   - Privacy manifest and Data safety notes, store metadata.
   - Release builds.

## 14. How to work with me

- At the start of each sprint, list the files you'll create or change and any package you want to add (with the reason).
- Keep explanations short and put decisions in code comments only where they aren't obvious.
- If something depends on an open question (context file, section 10) or on Kalshi TSV details, **stop and ask**. Don't guess.
- At the end of each sprint, give a short summary: what was built, how to run it, what's next, and any risks.

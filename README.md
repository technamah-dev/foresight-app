# Foresight

Foresight is a Flutter app (Android and iOS) for adults to follow and trade non-sports event
contracts (Economy, Crypto, Culture, Weather) against live market data from Kalshi. Phase 1, the
only phase being built, is practice mode: users trade with free practice points that have no cash
value and cannot be bought, sold, transferred or cashed out. Real-money trading is a later phase,
hidden behind a server feature flag and a compile-time guard, and it is never offered in India.

Status: Sprint 7 (hardening and store prep). Sprint 0 built the project structure, flavours, theme, routing
stubs, translations and the local check script. Sprint 1 added the API client (interceptors,
certificate pinning, token refresh), secure storage, the session, App Check, RASP, screen
protection, the biometric app lock, the redacting logger and the mock API with its fixtures.
Sprint 2 added the first screens: launch, welcome, sign-in with a one-time code, the region check,
age and risk disclosures, and account deletion. Sprint 3 added Home, the Markets list and Market
detail, with live prices and the probability chart. Sprint 4 added practice trading: the trade
sheet, the order result, positions (sell early, buy more), the resolved payout, the portfolio with
its forecast score, and the activity list. Sprint 5 added the profile and settings, limits with
session reminders, invite friends with the friends leaderboard, the AI brief, alerts with push,
and the Pro paywall. Sprint 6 added the Phase 2 shells: hidden real-money screens that end at a
Kalshi TSV stub (see "Phase 2 shells"). See the [Sprint 7 security review](docs/security/MASVS_REVIEW.md)
for the changes to the app and the remaining release requirements. The
[accessibility review](docs/accessibility/ACCESSIBILITY_REVIEW.md) covers automated checks,
contrast changes and the remaining device checks.

See the [mobile design gallery](docs/design/README.md) for 16 screens rendered with sample data.

## Requirements

| Tool | Version |
| --- | --- |
| Flutter | 3.47.5 exactly (stable channel). `pubspec.yaml` pins it, so `flutter pub get` fails on any other version. |
| Dart | 3.13.4 (ships with Flutter 3.47.5) |
| Java | 17 |
| Xcode | 27.2 is the version used for development. The minimum supported Xcode is undecided. |
| Ruby | macOS system Ruby (`/usr/bin/ruby`) with the `xcodeproj` gem 1.27.0 (`sudo /usr/bin/gem install xcodeproj -v 1.27.0`), only for `tool/ios_flavors.rb` |

Android: Gradle 9.3.1, Android Gradle Plugin 9.1.0, Kotlin 2.4.0, compileSdk 36, targetSdk 36,
minSdk 24, NDK 28.2.13676358. The SDK levels come from the Flutter Gradle plugin, not from this
repository.

iOS: deployment target 15.0, Swift 5.0. There is no Podfile: plugins come in through Swift
Package Manager, and the first iOS build downloads the Firebase SDK, which takes a few minutes.

Packages are listed in `pubspec.yaml`, and `pubspec.lock` pins their exact versions.

## Flavours

| Flavour | Entrypoint | Application / bundle id | Display name |
| --- | --- | --- | --- |
| `dev` | `lib/main_dev.dart` | `com.technamah.foresight.dev` | Foresight Dev |
| `staging` | `lib/main_staging.dart` | `com.technamah.foresight.staging` | Foresight Staging |
| `prod` | `lib/main_prod.dart` | `com.technamah.foresight` | Foresight |

Always pass both `--flavor` and `-t`, and make them match:

```sh
flutter run --flavor dev -t lib/main_dev.dart
flutter run --flavor staging -t lib/main_staging.dart
flutter run --flavor prod -t lib/main_prod.dart

flutter build apk --debug --flavor dev -t lib/main_dev.dart
flutter build ios --simulator --debug --flavor dev -t lib/main_dev.dart
```

For staging and prod builds, replace `dev` in both places. Staging and prod sell Pro only when
the build is given the flavour's public Android SDK key from RevenueCat. It is not a secret, but
it stays out of the repository:

```sh
flutter build apk --flavor staging -t lib/main_staging.dart \
  --dart-define=REVENUECAT_ANDROID_KEY=<the staging app's key from RevenueCat>
```

Release app bundles come from `tool/build_release.sh [staging|prod]`: the Dart code is obfuscated,
its debug symbols go to `build/symbols/<flavour>` (not in git; keep them to read crash stack
traces), and R8 shrinks the Android code and resources. Until the owner's Play upload key arrives,
release builds are signed with the debug key.

There is deliberately no `lib/main.dart` and no `default-flavor` in `pubspec.yaml`. A command
without `-t` or without `--flavor` fails instead of building the wrong configuration. If the two
disagree (for example `--flavor prod -t lib/main_dev.dart`), the app throws at startup.

VS Code: `.vscode/launch.json` has one run configuration per flavour.

Not decided or not set up yet:

- A prod API host. For now every flavour points at the staging backend on Cloud Run
  (`https://foresight-bff-775369890866.us-central1.run.app/v1`), and the dev flavour still answers
  from mock data.
- Enforced certificate pinning (see "Certificate pinning" below).
- RASP settings: the watcher e-mail and signing-certificate hashes.
- Pro in staging and prod: the RevenueCat project, the Play subscriptions, their prices and the
  SDK keys (open question S5-2 in `docs/sprints/SPRINT5_SPEC.md`).
- Firebase on iOS (iOS work is postponed).
- Release signing. No signed or store build is configured.
- The bundle ids above are placeholders until the app name is final.

## Checks

There is no paid CI: every check runs on a developer's Mac with one script.

```sh
tool/check.sh           # format, analyze, tests, iOS flavour check, Android + iOS dev builds,
                        # vulnerability scan (if osv-scanner is installed), outdated report
tool/check.sh --quick   # format, analyze and tests only
```

Turn on the pre-push hook once per clone, so `git push` runs the quick checks first:

```sh
git config core.hooksPath .githooks
```

Run the full `tool/check.sh` before opening or updating a pull request, and paste its last line
into the PR's "How it was tested" section. `flutter analyze` uses `very_good_analysis` and fails
on info-level lints too. For the vulnerability scan, install `osv-scanner` with Homebrew.

Golden images sit next to their tests, in `goldens/` folders. They use Flutter's test font until
the Inter files are added (`assets/fonts/README.md`). After an intended visual change, regenerate
them with `flutter test --update-goldens <test file>` and look at the new images before committing.

Dependabot (`.github/dependabot.yml`, free) opens weekly update pull requests for pub packages.
Check each one locally with `tool/check.sh` before merging.

## Folder structure

MVVM with GetX. The full target layout is in section 5 of the build spec; this is what exists
after Sprint 4.

```
lib/
  main_dev.dart, main_staging.dart, main_prod.dart   one entrypoint per flavour
  app/
    app.dart, bootstrap.dart      GetMaterialApp shell (privacy cover, app lock) and startup
    startup/                      Firebase, the app-wide services in start order, session expiry
    bindings/                     InitialBinding (app-wide dependencies) and the data layer
    routes/                       route names and the page table
    middlewares/                  route guards, and screen protection for sensitive pages
    theme/                        colours, typography, spacing, theme
    translations/                 every user-visible string (en_US only)
    widgets/                      shared widgets: buttons, the practice disclaimer, loading,
                                  error and empty views, the one-time code field, market cards,
                                  price pills, category chips, the probability chart, the tab bar,
                                  the trade summary, points, the Yes/No toggle, detail cards
  core/
    config/                       Flavor, Env, feature flags
    realtime/                     the latest-value throttle and reconnect backoff
    errors/                       AppFailure, AppException and the error mapper
    network/                      API client, Dio factory, interceptors, certificate pinning
    security/                     secure storage, App Check, RASP, screen protection, biometrics,
                                  app lock, privacy cover, log redaction
    services/                     navigation, dialogs, analytics, the session
    utils/                        Result, ViewState, logger, validators, a time-limited cache
  data/
    models/                       API models with strict JSON parsing
    datasources/remote/           one class per API area (auth, account, eligibility, config,
                                  markets, practice)
    datasources/mock/             mock API interceptor, routes and fixture loader
    realtime/                     live prices over the BFF's WebSocket, the dev mock, and
                                  LivePrices (live ticks, or a quiet refresh while offline)
    repositories/                 repository interfaces; impl/ holds the implementations
  domain/                         use cases that span repositories (the onboarding flow, Home's
                                  featured and trending markets)
  modules/                        one folder per screen: binding, view model, view
    app_lock/                     the lock screen over the whole app
    launch/                       loads the server state of a session, then routes
    welcome/, sign_up/, otp/      sign-in with a one-time code
    region_check/, age_risk/      eligibility, age and the risk disclosures
    account_deletion/             deletes the account
    home/                         the featured and trending markets, category shortcuts, Pro
    markets/                      search, category chips, sort, infinite scroll
    market_detail/                one market: live prices, the chart, rules, Buy Yes and Buy No
    trade_sheet/                  a practice order: side, amount, the estimate, confirm
    order_result/, position/      the fill, then the position: sell early or buy more
    payout/                       a settled position: the result and the payout
    portfolio/, activity/         the balance, forecast score and positions; the history
assets/mocks/                     JSON fixtures, bundled in the dev flavour only
test/                             mirrors lib/; flows/ walks whole journeys over the mock API
tool/ios_flavors.rb               generates the iOS flavours
docs/                             product context, build spec, sprint specs
```

## Firebase

There is one Firebase project per flavour: `foresight-tn-dev`, `foresight-tn-staging` and
`foresight-tn-prod`, each with its Android app registered under the flavour's application id.
Each flavour's `android/app/src/<flavour>/google-services.json` is client configuration, not a
secret, and is committed. Never commit a service-account key or any other server credential.

Firebase Cloud Messaging carries alert pushes in staging and prod (free; the backend sends them,
open question S5-1). iOS has no Firebase app yet (no `GoogleService-Info.plist`), so on iOS
Firebase does not start, App Check is off and there is no push. If Firebase fails to start on
Android, the app still starts, without App Check or push.

## App Check

Staging and prod request an App Check token for HTTP calls and WebSocket upgrades. Release
builds refuse to send either without a token. Debug and profile builds allow a missing token
for development. Dev uses fixtures. The staging backend monitors App Check. Production needs
server verification and enforcement before launch.

- Debug builds use the debug provider. On first run the Firebase SDK prints a debug secret to
  logcat. Add it in Firebase Console, App Check, Apps, Manage debug tokens, for the dev and
  staging apps.
- Release builds use Play Integrity. Each Android app must be registered for App Check with the
  SHA-256 of its release signing certificate.

## RASP

Runtime protection uses freeRASP: it detects root, emulators, debuggers, hooking, tampering and
unofficial installers. It does not start until the watcher e-mail and the signing-certificate
hashes are set in `Env` (open question Q1); until then it reports `notConfigured`. Once running,
it sends threat telemetry to Talsec, which belongs in the privacy policy and the Data safety form.
When the configured service reports a compromised device, the app warns once, blocks the Pro
store and blocks Phase 2 actions. Practice remains available. The reporter logs signal names
only until the backend supplies a reporting endpoint.

## Certificate pinning

The HTTP and WebSocket clients share an optional pinner. A pin is the base64 SHA-256 of the
server certificate's `SubjectPublicKeyInfo` (the HPKP `pin-sha256` format):

```sh
openssl s_client -connect HOST:443 -servername HOST </dev/null 2>/dev/null \
  | openssl x509 -pubkey -noout | openssl pkey -pubin -outform der \
  | openssl dgst -sha256 -binary | base64
```

Always ship two pins: the current key and a backup key that is generated in advance and kept
offline. `PinningConfig` rejects a single pin. To rotate the server key, first release an app
version whose pins include the new key, and keep the old pin until enough users have that
version. Pinning switches on by itself as soon as `Env` has a primary and a backup pin for the
flavour; until then staging and prod are unpinned. Dev uses mock data, so it is never pinned.

The staging backend runs on Cloud Run, which serves a Google-managed certificate. Google replaces
its key on its own schedule, and the pinner only checks the leaf, so a leaf pin would cut the app
off at the next rotation. Staging and prod remain unpinned pending the owner's S7-3 decision
about trust anchors or a separately managed domain. `project_status.md` lists
the current chain and its pins.

## Mock data

The dev flavour answers every API call from the JSON fixtures in `assets/mocks`, after a short
delay, so nothing leaves the device. The fixtures are bundled in the dev flavour only, so staging
and prod never ship them. Every fixture is marked as sample data (`SAMPLE-` tickers, `[Sample]`
titles) and `test/data/datasources/mock/fixtures_contract_test.dart` checks their shapes.

Plain `flutter test` does not bundle flavoured assets, so tests never rely on `rootBundle` alone:
they read fixtures from disk with `DiskAssetBundle`, or answer the `flutter/assets` channel from
disk when the code under test uses `rootBundle`.

## Onboarding

- On `/launch`, the app reads public `/config` before routing. If `minAppVersion` (major.minor.patch)
  exceeds Flutter's build name, an update screen blocks all routes. A later config load can
  also require an update. A failed fetch preserves offline behaviour.
- Signed-out users go to Welcome. For a signed-in user, Launch asks
  the server for eligibility and the account, applies them to the session, and opens Region
  check, Age and risk, or Home. A verified sign-in code also lands on Launch, so a fresh sign-in
  and a restart take the same path.
- Sign in and sign up are one flow: a phone number or email address, then a 6-digit code. The
  server says whether the user is new.
- Region check shows the server's answer: blocked, practice only (with an opt-in to hear when
  real money is available), or real money available. The app sends no device location.
- Age and risk shows the legal texts that `GET /config` sends (the app bundles none), asks for a
  date of birth and an "I understand" tick, then saves the date of birth and the consent version.
- Account deletion requires the checkbox, confirmation and a device check where available.
  A fresh server code still needs the S5-7 contract. Successful deletion signs the user out.
- In the dev flavour the mock API accepts any 6-digit code, and `GET /me` always reports the
  disclosures as not accepted, so Age and risk comes back after every restart.
- `test/flows/onboarding_flow_test.dart` walks the whole journey over the mock API: Launch to
  Home, then account deletion back to Welcome.

The backend contract these screens need is section 3 of `docs/sprints/SPRINT2_SPEC.md`.

## Privacy and store disclosures

The [store listing drafts](docs/store/LISTING.md) cover Google Play and the App Store, including the screenshot plan and pending approvals.

Sign-up and Profile both offer **Privacy policy**. Set `PRIVACY_POLICY_URL` to the public HTTPS
URL approved by the owner and counsel. `tool/build_release.sh` forwards this environment variable.
For a direct Flutter build or run, pass `--dart-define=PRIVACY_POLICY_URL="$PRIVACY_POLICY_URL"`.
Rebuild after changing it. The app sends only this URL to the OS. An unset or invalid value
shows an unavailable message. The placeholder is for development only.

The [Play Data safety draft](docs/store/DATA_SAFETY.md) lists the outstanding provider checks,
policy URL and web deletion route. The full local check compares the
[Runner privacy manifest](ios/Runner/PrivacyInfo.xcprivacy) with the copy in the iOS simulator app.
Review the combined SDK report from a release archive before submission.

## Markets

- Home, Markets, Portfolio and Profile are tabs. Switching tabs replaces the stack; Market detail
  opens on top. Profile is a placeholder until Sprint 5.
- Home shows the market with the most 24-hour volume as featured, then the next five as trending,
  with category shortcuts that open Markets filtered.
- Markets searches after a 300 ms pause (two characters at least), filters by category, and loads
  the next page as the list ends. The BFF filters one upstream page at a time, so a filtered page
  can be empty while more pages remain: the list loads up to five of those by itself, then offers
  "Load more".
- Market detail keeps its prices live and shows the chart for 1D, 1W, 1M or All. Buy Yes and Buy
  No open the trade sheet, and only while the market is open.
- Prices are live over the BFF's WebSocket. While it is not connected (the staging BFF answers
  `realtime_disabled` until Kalshi keys are set), Home and Market detail refresh every 15 s, and
  a failed refresh keeps what is on screen under a banner that prices may be out of date. In the
  dev flavour a mock sends sample ticks every 2 s.
- `test/flows/markets_flow_test.dart` walks Home, Markets (search, filter) and Market detail (a
  range, a live tick) over the mock API, then Buy Yes.

The contract with the BFF is in `docs/sprints/SPRINT3_SPEC.md`.

## Practice trading

- The trade sheet shows the side, its ask from the orderbook (read again every 15 s), the
  practice balance, an amount in whole points with quick amounts (10, 50, 100, 500), and the
  estimated shares, max payout and max loss: the fill decides. Confirm sends one order per
  intent, with an idempotency key that a retry after a network failure reuses.
- The order result shows the fill and leads to the position. A position shows its value and
  profit or loss, refreshes every 15 s, and can be sold early (after a confirmation) or added
  to. A settled position shows its payout: the result, the payout and the realized profit or
  loss.
- The Portfolio tab shows the balance, the open positions' value and the forecast score (the
  Brier score, lower is better, "—" until a forecast resolves), with Open and Settled tabs, pull
  to refresh and a refresh every 15 s. Activity lists the buys, sales, payouts and starting
  points by day, a page at a time.
- Every trading screen says that practice points have no cash value. Points are exact
  hundredths, never floating point, and the server decides balances, fills and settlement.
- In the dev flavour the mock API fills every order alike (100 shares at 0.42, in the order's
  market and side), holds the same open position in every market except the settled sample
  (`SAMPLE-GDP-26Q3`), and lists a fixed portfolio and activity.
- `test/flows/trading_flow_test.dart` walks Market detail, Buy Yes, a quick amount, the order
  result, the position and a sale, then the Portfolio tab, a payout and Activity over the mock
  API.

The contract with the BFF is section 3 of `docs/sprints/SPRINT4_SPEC.md`. The staging BFF only
stubs `/practice/*`, so practice trading works in the dev flavour until the backend's practice
engine exists (open question S4-1).

## Engagement

- Profile shows the name friends see (editable), the email or phone, the region, Pro, links to
  Alerts, Invite friends, Limits and Pro, the app lock switch, sign out (here or on every
  device) and Delete account.
- Limits sets a session reminder (off, or every so many minutes from the server's options). The
  reminder counts time in the foreground and restarts after 30 minutes away.
- Invite friends shows the user's code with Copy, how many friends joined, a field for a
  friend's code, and the friends leaderboard by forecast score. Portfolio and Profile link to it.
- The AI brief (Pro) shows why the odds moved, key dates, sources (shown, never opened) and the
  disclaimer, as the server's plain text. Without Pro it opens the paywall.
- Alerts lists the user's alerts. The bell on Market detail opens that market's alerts: big
  price moves, result and closing soon, and, with Pro, alerts at a price from 1 to 99. The
  first alert asks for the notification permission; refused, alerts are still saved.
- The Pro paywall lists the plans with the store's price, Subscribe, Restore purchases and the
  terms from `/config`, and reads `/me` again after a purchase: the server decides Pro.
- Push comes through Firebase Cloud Messaging in staging and prod: the app sends its token to
  the BFF after sign-in and opens the market of an alert the user taps. The dev flavour has no
  push, since its mock API sends none. Sign-out, expiry and deletion trigger best-effort FCM
  token deletion. The backend also needs to remove device associations (S5-1).
- Pro is sold through RevenueCat over Google Play Billing, in an Android build given RevenueCat's
  key (see "Flavours"); without it, staging and prod say "Pro isn't available yet." The dev
  flavour has a mock store: buying is free, turns Pro on in the mock `/me`, and its prices read
  `[TODO: price]`.

The contract with the BFF is section 3 of `docs/sprints/SPRINT5_SPEC.md`; its open questions
(S5-1 to S5-7) list what the backend and the owner still decide.

## Phase 2 shells

Real-money trading is not built. Sprint 6 adds hidden shells for it, so the Kalshi TSV integration
can slot in once its details arrive: the open questions S6-1 to S6-5 in
`docs/sprints/SPRINT6_SPEC.md` list them.

- Everything is hidden unless the build allows real money
  (`--dart-define=FORESIGHT_REAL_MONEY=true`, never in prod), the server's `realMoneyTrading` flag
  is on, and the server finds the user eligible. Otherwise a Phase 2 route lands on not-found
  (flag off) or Home (not eligible), and no entry point shows. Real money is never offered in
  India.
- Profile's "Real-money account" opens the hub (`/real-money`): it reads the region check again
  and lists the steps (verify identity, add funds, withdraw), Limits and support. Market detail's
  "Trade with real money" opens the order (`/markets/:ticker/real-money`): Yes or No and a number
  of contracts.
- Copy that depends on Kalshi or counsel reads `[TODO: ...]`: what each step needs, the price, fee
  and total, the limits, the disclosures and the support resources.
- Every action asks the gate first and is blocked on a compromised device; Place order also needs
  biometrics or the device passcode. Then it goes to `KalshiTsvRealMoneyRepository`, a stub that
  sends nothing and fails, so the screen says "Real-money trading isn't available yet."
- With real money open, Limits adds a "Real-money limits" section. Nothing in it can be changed
  yet.

The dev mock keeps real money off (its config turns the flag off and its region check says no), so
the shells show only in tests: `test/flows/real_money_flow_test.dart` walks them.

## App lock and screen protection

- A signed-in user who leaves the app for 5 minutes, or restarts it, must unlock it with
  biometrics or the device passcode. Devices with neither are never locked.
- The 5 minutes are timed with the device's boot clock as well as the wall clock, so moving the
  date back does not skip the lock. `lib/core/security/boot_clock.dart` reads it through
  `dart:ffi`: `CLOCK_BOOTTIME` on Android, `CLOCK_MONOTONIC` on iOS.
- The trade sheet, profile, account deletion and the Phase 2 money pages block screenshots and
  screen recording on Android. On iOS the app is covered in the app switcher.

## Rules that do not bend

The full list is section 3 of the build spec. The five that shape most decisions:

- No partner secrets in the app. Kalshi keys and signing logic live only on our backend, the app
  talks only to our backend, and it never asks users for broker API keys or passwords.
- Phase 1 is play money only: no purchase of points, no prizes with cash value, no cash-out.
  "Practice points have no cash value" is shown wherever points appear.
- The server decides. Balances, orders, fills, settlement and region eligibility come from the
  backend; the app displays them and sends intents.
- No real money in India, ever. Every Phase 2 path checks the `realMoneyTrading` flag (default
  off) and a compile-time guard that keeps prod builds locked.
- Nothing is invented. Legal text, prices, fees and Kalshi integration details stay as marked
  placeholders (`[TODO: legal copy]`) until they are provided, and the security requirements in
  section 9 of the build spec are acceptance criteria.

## iOS flavours

Xcode needs a scheme and three build configurations (`Debug-<flavour>`, `Profile-<flavour>`,
`Release-<flavour>`) per flavour. They are generated by a script instead of by hand in Xcode:

```sh
/usr/bin/ruby tool/ios_flavors.rb           # apply (running it again changes nothing)
/usr/bin/ruby tool/ios_flavors.rb --check   # exit 1 if the project is out of date, writes nothing
```

The script edits `ios/Runner.xcodeproj/project.pbxproj`, writes the `dev`, `staging` and `prod`
schemes, removes the unflavoured `Runner` scheme and the `Debug` / `Profile` / `Release`
configurations, and sets the display name in `ios/Runner/Info.plist`. To add or change a flavour,
edit the `FLAVORS` list in the script and run it again. Opening and saving the project in Xcode
can rewrite `project.pbxproj`; run `--check` afterwards.

Because the `Runner` scheme no longer exists, any tool that assumes `-scheme Runner` or
`-configuration Release` must be given the flavour's scheme and configuration.

## Documentation

- `docs/Foresight_Project_Context.md`: product, phases, compliance background.
- `docs/Foresight_Flutter_Build_Prompt.md`: the build spec (architecture, security requirements,
  testing gates, sprint plan).
- `docs/sprints/`: one spec per sprint, written before the sprint starts.

# Foresight

Foresight is a Flutter app (Android and iOS) for adults to follow and trade non-sports event
contracts (Economy, Crypto, Culture, Weather) against live market data from Kalshi. Phase 1, the
only phase being built, is practice mode: users trade with free practice points that have no cash
value and cannot be bought, sold, transferred or cashed out. Real-money trading is a later phase,
hidden behind a server feature flag and a compile-time guard, and it is never offered in India.

Status: Sprint 0 (scaffold). There are no product screens yet, only the project structure,
flavours, theme, routing stubs, translations and the local check script.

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

iOS: deployment target 15.0, Swift 5.0. There is no Podfile.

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

For staging and prod builds, replace `dev` in both places.

There is deliberately no `lib/main.dart` and no `default-flavor` in `pubspec.yaml`. A command
without `-t` or without `--flavor` fails instead of building the wrong configuration. If the two
disagree (for example `--flavor prod -t lib/main_dev.dart`), the app throws at startup.

VS Code: `.vscode/launch.json` has one run configuration per flavour.

Not decided or not set up yet:

- API hosts. `lib/core/config/env.dart` uses placeholder hosts on the reserved `.invalid` domain,
  and the dev flavour is set to use mock data.
- Release signing. No signed or store build is configured.
- Firebase projects per flavour.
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

Dependabot (`.github/dependabot.yml`, free) opens weekly update pull requests for pub packages.
Check each one locally with `tool/check.sh` before merging.

## Folder structure

MVVM with GetX. The full target layout is in section 5 of the build spec; this is what exists
after Sprint 0.

```
lib/
  main_dev.dart, main_staging.dart, main_prod.dart   one entrypoint per flavour
  app/
    app.dart, bootstrap.dart      GetMaterialApp shell and startup
    bindings/                     InitialBinding (app-wide dependencies)
    routes/                       route names and the page table
    middlewares/                  auth, onboarding, eligibility, feature-flag and Pro route guards
    theme/                        colours, typography, spacing, theme
    translations/                 every user-visible string (en_US only)
  core/
    config/                       Flavor, Env, feature flags
    errors/                       AppFailure
    services/                     NavigationService, SessionService
    utils/                        Result, ViewState
  modules/                        one folder per screen: binding, view model, view
test/                             mirrors lib/
tool/ios_flavors.rb               generates the iOS flavours
docs/                             product context and build spec
```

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

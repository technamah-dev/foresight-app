# Foresight: project status

Last updated: 2026-12-11. Work is **paused** at the owner's request. Nothing is running.

## Where things are

| Piece | State | Where |
| --- | --- | --- |
| Sprint 0, scaffold | Done and merged | `main` (PR #1) |
| Sprint 1, core and security | Paused mid-build, does not compile yet | branch `sprint-1-core-security` |
| Firebase | Projects created, Android apps registered | Google account `technamah.dev` |
| Backend (BFF) | Paused mid-build, not deployed | private repo `technamah-dev/foresight-backend`, branch `main` |
| iOS | Postponed by the owner ("we'll do it later") | n/a |

Repos (both private): `technamah-dev/foresight-app` (this one) and `technamah-dev/foresight-backend`.

## Sprint 0 (done)

- Flavours dev / staging / prod. Android uses `productFlavors`; iOS uses `tool/ios_flavors.rb`. The entrypoints are `lib/main_<flavor>.dart`, and there is no `lib/main.dart` on purpose.
- Core types (`Result`, `ViewState`, `AppFailure`), `Env`, feature flags with a compile-time real-money guard, session and navigation services, routing with five middlewares, theme, translations. 233 tests.
- The app has been checked running on an Android phone (SM G970U, dev flavour).
- **Checks run locally only:** `tool/check.sh` runs everything, and `tool/check.sh --quick` runs format, analyze and tests. A pre-push hook runs the quick checks (`git config core.hooksPath .githooks`). GitHub Actions was removed: GitHub must cost nothing.

## Sprint 1 (paused)

**Spec.** [`docs/sprints/SPRINT1_SPEC.md`](docs/sprints/SPRINT1_SPEC.md) is complete. It holds the file list, owners, interfaces, verified package versions and the test plan. The Sprint 0 spec is next to it.

**Planned packages** (verified to resolve on Flutter 3.47.5):

| Package | Version |
| --- | --- |
| dio | ^5.11.1 |
| flutter_secure_storage | ^11.2.0 |
| firebase_core | ^5.2.0 |
| firebase_app_check | ^0.5.2 |
| local_auth | ^3.0.3 |
| freerasp | ^9.1.0 |
| crypto | ^3.0.8 |
| uuid | ^4.7.0 |
| fake_async (tests only) | ^1.3.3 |

**Already written on the branch.** These files are partial and untested:
- Network: `lib/core/network/`, `lib/core/errors/app_exception.dart`, `error_mapper.dart`, and changes to `session_service.dart`.
- Device security: `lib/core/security/`, `lib/modules/app_lock/`, `lib/app/middlewares/screen_protection_middleware.dart`, and changes to `MainActivity.kt` and `styles.xml` (FLAG_SECURE).
- Logging and mocks: `lib/core/utils/logger.dart`, `lib/data/`.
- Test fakes in `test/helpers/`.
- Per-flavour `google-services.json` in `android/app/src/{dev,staging,prod}/`.

**Why it doesn't compile.** The spec's Phase 0 never ran. That phase is the integrator adding the packages above to `pubspec.yaml` and applying the Google Services Gradle plugin. `flutter analyze` reports about 120 errors, mostly "package:dio not found". The Sprint 0 tests still pass (233).

**To resume:**
1. Do Phase 0 from the spec: add the dependencies, apply the Gradle plugin, add the translation keys, and copy the interface files exactly as written.
2. Finish the three owners' files: network, device and data.
3. Wire the bindings.
4. Run `tool/check.sh` until it passes, then review and open the PR.

**Open questions from the spec:**
- **freeRASP setup.** It needs a watcher email and the SHA-256 of every signing key, and its free tier sends threat telemetry to Talsec. Until that's accepted, RASP reports "not configured".
- **Compromised-device reports.** There's no backend endpoint for them, so they are only logged for now.
- **Error envelope.** The backend must confirm the assumed shape `{"error":{"code","fields"}}`.
- **App Check registration.** Debug tokens and the release SHA-256 must be registered in the Firebase console.
- **iOS Keychain.** It survives an uninstall, so a reinstall can restore an old session. Planned fix in Sprint 2.
- **Certificate pins.** The staging and prod SPKI pins are needed once the backend has a real host.

## Firebase

Created on the free Spark plan, owner `technamah.dev`:

| Flavour | Project | Android package |
| --- | --- | --- |
| dev | `foresight-tn-dev` | `com.technamah.foresight.dev` |
| staging | `foresight-tn-staging` | `com.technamah.foresight.staging` |
| prod | `foresight-tn-prod` | `com.technamah.foresight` |

This Mac's debug signing SHA-1 and SHA-256 are registered on dev and staging. No iOS apps yet.

## Backend (paused)

**Stack.** Node.js and TypeScript in `technamah-dev/foresight-backend`, with a Dockerfile for Cloud Run.

**What exists:**
- `/v1/health`, plus market list, detail, orderbook and candles proxied from Kalshi's **demo** host, with caching and a rate-limit token bucket.
- A WebSocket feed and a request signer.
- An App Check verifier.
- 501 stubs for auth, OTP, region, points, orders, portfolio and Pro.
- Tests, `tool/check.sh`, and the scripts `tool/deploy-staging.sh` and `tool/spki-pins.sh`. These scripts were never run.

**Not done:**
- Nothing is deployed.
- The Cloud Run API is not enabled.
- **Billing is not linked to `foresight-tn-staging`, and no budget exists yet.** The owner chose the Cloud Run free tier with the existing billing account `017517-4E0C3E-BAD535` and a budget alert of about $1.

**Next:**
1. Finish and test locally.
2. Link billing and create the budget.
3. Deploy with `tool/deploy-staging.sh`.
4. Take the staging URL and pins into the app's `lib/core/config/env.dart` and pinning config.

## Decisions by the owner

- Apple team `MYR439P79J` is not TechNamah's and has been removed. Device and App Store builds need the real team ID.
- Use staging API hosts for now. Account deletion needs sign-in only.
- Commits are authored as **TechNamah** (`329058499+technamah-dev@users.noreply.github.com`).
- All git and GitHub work happens in the terminal with `git` and `gh`. No paid GitHub features.
- The backend is hosted on the Cloud Run free tier.

## Still needed from the owner

- TechNamah's Apple team ID, when iOS resumes.
- The Inter font files (see `assets/fonts/README.md`).
- **Two colour pairs below 4.5:1 contrast.** Decide whether to adjust "No" `#C2410C` on `#FFEBDD` and muted `#64748B` on `#F1F5F9`.
- Acceptance of freeRASP's telemetry terms, or a different RASP choice.

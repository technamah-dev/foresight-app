# Foresight: project status and handover

Last updated 2026-12-18. **Sprints 0 to 28 are merged.** On 2026-12-17 the owner asked for every app and backend PR to be merged; `main` passed the full `tool/check.sh`. On 2026-12-18 the owner applied for Kalshi's data licence and asked for its first two requirements (F1, F2) as Sprint 23, merged the same day; backend `main` fb21ccf (Sprint 25) is on staging. The same day the owner asked for a light and dark option in settings (Sprint 24); it and the Sprint 23 phone fix (#27) were merged. Then the [Kalshi data-handling record](docs/partners/kalshi/data-handling-record.md) (#30) and Sprint 25, which sends only the top of the order book (#31, backend #11), were merged and deployed; app `main` 92e6498. Later that day the owner approved Firestore for accounts and the practice ledger (launch decision A3); Sprint 26, accounts on Firestore, was merged the same day (backend #13, app docs #36); backend `main` e31f140 isn't deployed, since staging keeps the account routes closed. Sprint 27, the practice ledger on Firestore, was merged the same day (backend #14, `main` 65f1c6f, not deployed; app docs #37). Sprint 28, engagement data on Firestore, was merged the same day (backend #15, `main` 32efd43, not deployed; app docs #38). What's left waits on the owner: see [launch decisions](docs/OWNER_DECISIONS.md). Start with the [final handover](#final-handover-2026-12-17) below.

> **If you are an AI agent or developer picking this up:** this file is the single source of truth. Do these in order:
> 1. Read this file top to bottom.
> 2. Do the setup in section 3.
> 3. Take the **first unchecked task** in section 5 and finish it completely. If none is left, ask the owner what comes next; meanwhile work only on review comments.
>
> Follow the rules in section 2 for everything you do. When a task is done, tick it here, update "Last updated", commit and push.

---

## Final handover (2026-12-17)

### Where it stands

- **Update, 2026-12-18.** This handover is a snapshot of 2026-12-17. Since then the owner asked for Sprint 23 (the Kalshi licence's credit and backend protection), Sprint 24 (a theme setting in Profile) and Sprint 25 (top of the order book only), all merged, with the backend on staging. The [Kalshi data-handling record](docs/partners/kalshi/data-handling-record.md) was written the same day. For the current state, read the header line and the Sprint 23 to 25 handovers in section 4.
- **The Phase 1 app is built, in practice mode with points.** It covers onboarding, markets with live prices, practice trading, portfolio and results, alerts and push, the AI brief, Pro, invite friends, limits, profile and account deletion. The Phase 2 real-money screens are shells behind a flag and do nothing until Kalshi's TSV details arrive.
- **Every task in section 5 is ticked.** Sprints 0 to 22 are built. All of them are merged into `main`: Sprint 0 as [#1](https://github.com/technamah-dev/foresight-app/pull/1), and Sprints 1 to 22 as [#2](https://github.com/technamah-dev/foresight-app/pull/2) to [#23](https://github.com/technamah-dev/foresight-app/pull/23), in order, with merge commits, on 2026-12-17. The [review queue](#4-current-state) lists them all.
- **Backend.** On 2026-12-17 the owner asked for backend PRs [#1](https://github.com/technamah-dev/foresight-backend/pull/1) to [#9](https://github.com/technamah-dev/foresight-backend/pull/9) (Sprints 8 to 16) to be merged and deployed. They were merged into `main` in order with merge commits, after `tool/check.sh` passed on the Sprint 16 branch (137 tests, 96.6% line coverage), and `main` [8bad3f8](https://github.com/technamah-dev/foresight-backend/commit/8bad3f8) is deployed to Cloud Run staging. Market list, detail, order book and candles answer 200 from Kalshi demo data. **Auth, account, config, eligibility, practice, alerts and referral routes still answer 501 by design.** Those sprints run on test-only SQLite, and the default entry point keeps them closed until the owner approves durable storage, key lifecycle, delivery and retention (backend `ACCOUNTS.md`, `PRACTICE.md`; questions 16 and 19 to 21). Sprints 17 to 22 changed only the app.
- **Checks.** The last full `tool/check.sh` on `sprint-22-dark-theme` ended with `All checks passed.`: 2,199 tests (and the screen tests again in dark), view models at 99.4% and repositories at 100% line coverage, the Android dev debug build, the iOS simulator build, the privacy manifest and the OSV scan. The only warning is the known `freerasp` Kotlin migration warning.
- **Nothing costs money yet** beyond the staging Cloud Run project, which has a ₹100 monthly budget alert and at most 2 instances. Firebase is on the free Spark plan. There are no GitHub Actions.

### Phone test (Samsung Galaxy S10e, Android 12, 2026-12-17)

The dev build (mock data) was driven over USB with `adb` through every Phase 1 journey: sign-up and onboarding, Home with live ticks, Market detail, the trade sheet, order, position, Portfolio, Markets, the watchlist, market alerts, the notifications inbox, Pro with the mock store, the AI brief, custom alerts, invite friends, session reminders (the 15-minute reminder fired), the app lock's system prompt, the app switcher and account deletion. No Flutter errors were logged. The trade sheet and Profile block screenshots, and the app switcher shows a blank card for them.

- **Mock data limits, not app bugs.** Every market shared one price history and one order book, so the chart and trade price disagreed with the headline chance. Orders returned one canned fill, the balance and portfolio never changed, and the alerts list and session reminder always read back the same. Sprint 21 fixed all of these in the mock layer, so practice trading can now be tried on the dev build.
- **Fixed after the test: 200% text.** The Welcome title broke mid-word ("Foresig / ht"); it now shrinks to fit on one line. Wrapped button labels touched their borders; buttons now have 8 px vertical padding, and the Welcome sign-in label is centred. On Sign up, from 130% text the channel toggle drops its icons and the phone fields stack, so "Code" and "Phone number" show in full. Widget tests didn't catch these, because a mid-word break or crowded label is not an overflow; new tests cover each fix.
- **Cold start (build prompt §8, target under 2 s), measured 2026-12-17:** a dev-flavour profile build (arm64) on the S10e, launched from force-stopped with `am start -W`. Seven cold starts took 970 to 1,058 ms (median 1,004 ms). The very first launch after installing took 1,912 ms. `MainActivity` is a `FlutterFragmentActivity` that renders to a surface, so Android waits for Flutter's first frame before it draws: these times are to the first Flutter frame. Not measured: release builds, or the time until Home can be used (signed in, the app lock appears first).
- **Not tested:** passing the fingerprint or PIN prompts (they need the owner), real push notifications, and the staging or prod builds.

### Review pause

The owner paused new sprints on 2026-12-17, then the same day asked for Sprint 21 (realistic mock data), approved the dark palette for Sprint 22, and asked for every PR to be merged. On 2026-12-18 the owner asked for Sprints 23, 24 and 25 by name. Otherwise, start no further sprint until the owner answers the [launch decisions](docs/OWNER_DECISIONS.md); those answers decide the next sprint (most likely moving the backend's accounts and practice data to durable storage).

### Review and merge

Done on 2026-12-17. App PRs #2 to #23 and backend PRs #1 to #9 were merged in order with merge commits, retargeting each to `main`. The full `tool/check.sh` on app `main` passed: 2,199 tests, then all 722 screen tests in the dark theme, view models at 99.4% and repositories at 100%, and the Android and iOS builds. Backend `main` 8bad3f8 is deployed to staging. New work now starts from `main`, one branch and PR per sprint.

### What is not done, and why

| Item | Waiting on | Where |
| --- | --- | --- |
| Legal texts, terms and privacy URLs, minimum ages, store listing copy | Owner and counsel | Section 7, questions 13 and 18 |
| Pro prices and store products, RevenueCat project | Owner (costs money) | Questions 17 and 22 |
| Real sign-in (SMS codes cost money), practice ledger storage, alert delivery | Owner decisions on paid or new GCP services | Questions 16, 19 to 21 |
| Live Kalshi socket, production data | Kalshi's approval of the data-only application (submitted 2026-12-18, reference `INST_1797563233314_k7t0ni9kl`; identity verification done the same day), then a production API key in Secret Manager. Licence work F1–F6 in [launch decisions](docs/OWNER_DECISIONS.md); how we handle the data is in the [data-handling record](docs/partners/kalshi/data-handling-record.md) | Question 10, context doc §8 |
| Phase 2 real money | Kalshi TSV application and integration details | Question 10 |
| Saving Kalshi market data on the device between launches | Not done on purpose: the licence allows caching only as needed for display (§3b), so short-term only, no long-term archive | Question 23 (resolved) |
| Release signing, final app name and bundle IDs, prod API host | Owner | Questions 9 and 12 |
| Certificate pinning for Cloud Run | Owner, proposal in question 11 | Question 11 |
| freeRASP watcher email and signing key hashes | Owner | Question 4 |
| Verified App Links | A real domain to host the verification file | Build prompt §9 |
| Analytics consent | A provider choice and consent text | Question 13 |
| iOS | Postponed by the owner; needs TechNamah's Apple team ID | Question 1 |
| Turning on the backend's account, practice and engagement routes (merged and deployed to staging, still closed) | Owner decision on durable storage and delivery, which may cost money | Questions 16, 19 to 22 |

### Resuming

When the owner says to continue, re-read sections 6 and 7 for new decisions and answers first. The answered questions decide the next sprint, since almost all remaining work depends on them. No app-only idea is left: the dark theme was built in Sprint 22.

---

## 1. What the project is

**Foresight** is a Flutter app for Android and iOS. Adults use it to follow and trade non-sports event contracts (Economy, Crypto, Culture, Weather), using live market data from Kalshi.

- **Phase 1** (the only phase being built) is **practice mode**. Users trade free practice points that have no cash value.
- **Phase 2** (real money) is a later phase, hidden behind a backend flag and a compile-time guard. It is never offered in India.

**Owner:** TechNamah. Read the docs below fully before writing code:
- [`docs/Foresight_Project_Context.md`](docs/Foresight_Project_Context.md): the product, Kalshi facts, design tokens and open questions.
- [`docs/Foresight_Flutter_Build_Prompt.md`](docs/Foresight_Flutter_Build_Prompt.md): the build spec. It covers architecture, rules, the backend contract (§7), security (§9) and the sprint plan (§13).
- [`docs/sprints/`](docs/sprints/): the detailed spec for each sprint, with file lists, owners, interfaces and package versions.

**Repositories** (both private, GitHub organisation/user `technamah-dev`):

| Repo | What | Local folder on the owner's Mac |
| --- | --- | --- |
| `technamah-dev/foresight-app` | Flutter app (this repo) | `~/TechNamah/Technamah_Products/PolyMarket` |
| `technamah-dev/foresight-backend` | Backend-for-frontend (BFF), Node.js + TypeScript | `~/TechNamah/Technamah_Products/foresight-backend` |

---

## 2. Rules (all of them apply, always)

### Owner's working rules
1. **Never pay for anything.**
   - No GitHub Actions or other paid CI, ever: do not add `.github/workflows`. All checks run locally on the Mac.
   - Free GitHub features (Dependabot, private repos) are fine.
   - Cloud costs must stay inside free tiers, with a budget alert. Ask before anything that could cost money.
2. **Use the terminal for all git and GitHub work.** That means `git pull`, `git push`, and `gh pr create`, `gh pr view`, `gh pr merge` and the rest of `gh`. Never use an app's commit or PR buttons.
3. **Commit as TechNamah**, not as a personal account. In every clone, run:
   ```bash
   git config user.name "TechNamah"
   git config user.email "329058499+technamah-dev@users.noreply.github.com"
   ```
   Commit messages follow Conventional Commits (`feat:`, `fix:`, `chore:`, `docs:`, `test:`, `wip:`).
4. **One sprint at a time, one branch and one PR per sprint.**
   - Branch `sprint-N-<slug>` from an up-to-date `main`.
   - Open the PR with `gh pr create`. Its description says what was built, how it was tested (paste the last line of `tool/check.sh`), the decisions made and the open questions.
   - The owner reviews, then the PR is merged with `gh pr merge --merge`.
   - Do not start the next sprint before the previous PR is merged.
5. **Before every push and every PR**, run `tool/check.sh` (full), and it must end with `All checks passed.` The pre-push hook runs `tool/check.sh --quick`. Never use `--no-verify`, except to save deliberately paused work-in-progress, and say so.
6. **Do not upgrade the Flutter SDK.**
   - Flutter is pinned to exactly **3.47.5** (Dart 3.13.4) in `pubspec.yaml`.
   - New packages must resolve on that SDK. Verify with `flutter pub add` and `flutter analyze`.
7. **iOS is postponed** ("we'll do it later"). Keep the iOS simulator build compiling (it is part of `tool/check.sh`), but add no iOS-only features or Firebase iOS apps, and don't run on iPhone, until the owner says so.
8. **Stop and ask the owner** when something depends on an open question, a legal text, a price or fee, a Kalshi TSV detail, or anything that costs money. Never guess these.
9. **Keep this file current.** Update it whenever a task finishes or a decision is made.

### Product rules (from the build prompt §3, non-negotiable)
1. **No partner secrets in the app.** Kalshi keys and signing live only on the backend. The app talks only to our BFF.
2. **Never ask users for broker keys** or passwords for Kalshi or any other broker.
3. **Phase 1 is play money only.**
   - No buying points, no cash prizes, no cash-out and no sweepstakes.
   - Show "Practice points have no cash value" wherever points appear.
4. **The server decides** balances, orders, fills, settlement and region eligibility. The app only displays them.
5. **No real money in India, ever.** Region is decided server-side.
6. **Kalshi data is display-only.**
   - No export, download or redistribution, and no changes to prices.
   - Show attribution if the licence needs it.
   - Always show each market's rules and resolution source.
7. **Store rules.**
   - Pro, sold through RevenueCat, is the only in-app purchase.
   - In-app account deletion and an age gate are required, with adults-only ratings in both stores.
8. **Every Phase 2 path** checks the backend `realMoneyTrading` flag (default false) **and** the compile-time guard (`RealMoneyGuard`).
9. **Security** requirements in build prompt §9 are acceptance criteria.
10. **Don't invent** legal text, prices, fees or Kalshi TSV details. Use `[TODO: ...]` placeholders and ask.
11. **Never commit** secrets, keystores, `.env` files or Firebase/GCP service-account JSON. `google-services.json` is client config and is fine to commit.
12. **Never suggest a VPN** in copy or code.

### Code rules
- The architecture is MVVM with GetX, exactly as in build prompt §5: View (`GetView<VM>`) → ViewModel (`GetxController`) → Repository (`Result<T>`) → DataSource, with one `Bindings` per route.
  - No logic in views.
  - Every user-visible string is a translation key in `lib/app/translations/en_us.dart`, used with `.tr`. That file's keys stay sorted, and a test checks this.
  - Widgets read colours from the theme (`Theme.of(context)`, `SemanticColors`), never from `AppColors`.
- `very_good_analysis` runs with strict modes, and info-level lints fail the build. `dart format` is enforced.
- Write tests for everything. They mirror `lib/` under `test/`, and the shared fakes live in `test/helpers/`.
- `lib/main.dart` deliberately does not exist. Always build and run with both `--flavor <f>` and `-t lib/main_<f>.dart`.

---

## 3. Setup on a new machine or account

The machine needs:
- Flutter **3.47.5** exactly and Dart 3.13.4.
- Java 17 and the Android SDK (compileSdk 36, minSdk 24).
- Xcode (any recent version) and the macOS system Ruby `/usr/bin/ruby`, with `sudo /usr/bin/gem install xcodeproj -v 1.27.0`.
- Node.js 24 for the backend, plus Java 21 for its Firestore emulator tests (`brew install openjdk@21`; keg-only, so the Android build keeps Java 17).
- `gh`, the `firebase` CLI and `gcloud`.

```bash
# GitHub: sign in as technamah-dev, or as an account invited to both private repos
gh auth login

# Clone, if the folders don't exist yet
git clone https://github.com/technamah-dev/foresight-app.git
git clone https://github.com/technamah-dev/foresight-backend.git

# App repo: identity, pre-push hook, packages
cd foresight-app
git config user.name "TechNamah"
git config user.email "329058499+technamah-dev@users.noreply.github.com"
git config core.hooksPath .githooks
flutter pub get

# Backend repo: identity, packages
cd ../foresight-backend
git config user.name "TechNamah"
git config user.email "329058499+technamah-dev@users.noreply.github.com"
npm ci

# Firebase and Google Cloud: sign in as technamah.dev@gmail.com
firebase login
gcloud auth login
```

Run the app on an Android phone or emulator:

```bash
flutter run --flavor dev -t lib/main_dev.dart
```

Checks:

```bash
tool/check.sh           # app: everything
tool/check.sh --quick   # app: format, analyze, tests and the coverage floor
```

The backend also has its own `tool/check.sh`. Both scripts run the OSV vulnerability scan when `osv-scanner` is installed (`brew install osv-scanner`, free; installed on the owner's Mac on 2026-12-12).

**Android signing.** Debug builds use the default debug keystore. If you are on a different Mac, register its debug SHA-1 and SHA-256 on the Firebase dev and staging Android apps:

```bash
keytool -list -v -keystore ~/.android/debug.keystore -alias androiddebugkey -storepass android
firebase apps:android:sha:create <APP_ID> <SHA> --project foresight-tn-dev
```

Repeat the second command with `--project foresight-tn-staging`.

---

## 4. Current state

### Review queue

Sprints 0–15 checked against GitHub on 2026-12-16. Sprints 16 to 22 added on 2026-12-17. The app and backend reviews are separate. Each stack is ordered from oldest to newest. See section 5 for completed tasks and section 7 for rollout decisions.

| Sprint and plan | Review status | App PR | Backend PR |
| --- | --- | --- | --- |
| [0 · Scaffold](docs/sprints/SPRINT0_SPEC.md) | Merged | [#1](https://github.com/technamah-dev/foresight-app/pull/1) | — |
| [1 · Core and security](docs/sprints/SPRINT1_SPEC.md) | Merged | [#2](https://github.com/technamah-dev/foresight-app/pull/2) | — |
| [2 · Onboarding](docs/sprints/SPRINT2_SPEC.md) | Merged | [#3](https://github.com/technamah-dev/foresight-app/pull/3) | — |
| [3 · Markets](docs/sprints/SPRINT3_SPEC.md) | Merged | [#4](https://github.com/technamah-dev/foresight-app/pull/4) | — |
| [4 · Practice trading](docs/sprints/SPRINT4_SPEC.md) | Merged | [#5](https://github.com/technamah-dev/foresight-app/pull/5) | — |
| [5 · Engagement](docs/sprints/SPRINT5_SPEC.md) | Merged | [#6](https://github.com/technamah-dev/foresight-app/pull/6) | — |
| [6 · Phase 2 shells](docs/sprints/SPRINT6_SPEC.md) | Merged | [#7](https://github.com/technamah-dev/foresight-app/pull/7) | — |
| [7 · Hardening and store preparation](docs/sprints/SPRINT7_SPEC.md) | Merged | [#8](https://github.com/technamah-dev/foresight-app/pull/8) | — |
| [8 · Authentication and accounts](docs/sprints/SPRINT8_SPEC.md) | Merged | [#9](https://github.com/technamah-dev/foresight-app/pull/9) | [#1](https://github.com/technamah-dev/foresight-backend/pull/1) (merged) |
| [9 · Practice trading backend](docs/sprints/SPRINT9_SPEC.md) | Merged | [#10](https://github.com/technamah-dev/foresight-app/pull/10) | [#2](https://github.com/technamah-dev/foresight-backend/pull/2) (merged) |
| [10 · Engagement backend](docs/sprints/SPRINT10_SPEC.md) | Merged | [#11](https://github.com/technamah-dev/foresight-app/pull/11) | [#3](https://github.com/technamah-dev/foresight-backend/pull/3) (merged) |
| [11 · Saved markets, notifications and Pro](docs/sprints/SPRINT11_SPEC.md) | Merged | [#12](https://github.com/technamah-dev/foresight-app/pull/12) | [#4](https://github.com/technamah-dev/foresight-backend/pull/4) (merged) |
| [12 · Notification controls](docs/sprints/SPRINT12_SPEC.md) | Merged | [#13](https://github.com/technamah-dev/foresight-app/pull/13) | [#5](https://github.com/technamah-dev/foresight-backend/pull/5) (merged) |
| [13 · Leaderboard privacy](docs/sprints/SPRINT13_SPEC.md) | Merged | [#14](https://github.com/technamah-dev/foresight-app/pull/14) | [#6](https://github.com/technamah-dev/foresight-backend/pull/6) (merged) |
| [14 · Invite controls](docs/sprints/SPRINT14_SPEC.md) | Merged | [#15](https://github.com/technamah-dev/foresight-app/pull/15) | [#7](https://github.com/technamah-dev/foresight-backend/pull/7) (merged) |
| [15 · Session controls](docs/sprints/SPRINT15_SPEC.md) | Merged | [#16](https://github.com/technamah-dev/foresight-app/pull/16) | [#8](https://github.com/technamah-dev/foresight-backend/pull/8) (merged) |
| [16 · Alert retries](docs/sprints/SPRINT16_SPEC.md) | Merged | [#17](https://github.com/technamah-dev/foresight-app/pull/17) | [#9](https://github.com/technamah-dev/foresight-backend/pull/9) (merged) |
| [17 · Watchlist search and sorting](docs/sprints/SPRINT17_SPEC.md) | Merged | [#18](https://github.com/technamah-dev/foresight-app/pull/18) | — |
| [18 · Offline banner and kept data](docs/sprints/SPRINT18_SPEC.md) | Merged | [#19](https://github.com/technamah-dev/foresight-app/pull/19) | — |
| [19 · Pause updates on covered screens](docs/sprints/SPRINT19_SPEC.md) | Merged | [#20](https://github.com/technamah-dev/foresight-app/pull/20) | — |
| [20 · Quality gates](docs/sprints/SPRINT20_SPEC.md) | Merged | [#21](https://github.com/technamah-dev/foresight-app/pull/21) | — |
| [21 · Realistic mock data](docs/sprints/SPRINT21_SPEC.md) | Merged | [#22](https://github.com/technamah-dev/foresight-app/pull/22) | — |
| [22 · Dark theme](docs/sprints/SPRINT22_SPEC.md) | Merged | [#23](https://github.com/technamah-dev/foresight-app/pull/23) | — |
| [23 · What the Kalshi data licence requires](docs/sprints/SPRINT23_SPEC.md) | Merged, with the phone fix [#27](https://github.com/technamah-dev/foresight-app/pull/27) | [#25](https://github.com/technamah-dev/foresight-app/pull/25) | [#10](https://github.com/technamah-dev/foresight-backend/pull/10) (merged) |
| [24 · Theme setting](docs/sprints/SPRINT24_SPEC.md) | Merged | [#28](https://github.com/technamah-dev/foresight-app/pull/28) | — |
| [25 · Top of the book only](docs/sprints/SPRINT25_SPEC.md) | Merged | [#31](https://github.com/technamah-dev/foresight-app/pull/31) | [#11](https://github.com/technamah-dev/foresight-backend/pull/11) (merged, on staging) |
| [26 · Accounts on Firestore](docs/sprints/SPRINT26_SPEC.md) | Merged | [#36](https://github.com/technamah-dev/foresight-app/pull/36) (docs) | [#13](https://github.com/technamah-dev/foresight-backend/pull/13) (merged; not deployed, nothing to change on staging) |
| [27 · Practice ledger on Firestore](docs/sprints/SPRINT27_SPEC.md) | Merged | [#37](https://github.com/technamah-dev/foresight-app/pull/37) (docs) | [#14](https://github.com/technamah-dev/foresight-backend/pull/14) (merged; not deployed, nothing to change on staging) |
| [28 · Engagement on Firestore](docs/sprints/SPRINT28_SPEC.md) | Merged | [#38](https://github.com/technamah-dev/foresight-app/pull/38) (docs) | [#15](https://github.com/technamah-dev/foresight-backend/pull/15) (merged; not deployed, nothing to change on staging) |

### Sprint 28 handover

- The owner asked for Sprint 28 on 2026-12-18. Backend only; the app's code is unchanged. Watchlists, alerts, notices, devices and the push queue, Pro membership, invitations and the friends leaderboard now run on Firestore too. The rules are storage-free (`src/engagement/rules.ts`, plus the brief and subscription rules in `library.ts`); the routes call `EngagementService`.
- Firestore: per account, `people/{owner}` (ordering counter, invite code, push pause, sharing, subscription, invite limits) with `watches` and `notices` (newest 100) under it; top level `alerts`, `devices`, `inbox`, `offsets`, `invites`, `retiredInvites`, `joins` and `storeEvents`. Ending a session removes its devices and queued pushes in the same transaction; account erasure removes the rest and keeps a guest's one redemption.
- The engagement suite runs on both stores (two new store-neutral tests); the schema upgrade and forced rollback tests stay SQLite only.
- **Not done, on purpose:** the SQLite store is not removed (list AB had "then retire the SQLite store"). It is still what the schema upgrade and rollback tests and the app's loopback test run on; removing it would drop those tests and make the loopback test need Java and the emulator. It is test-only and never deployed. On 2026-12-18 the owner decided to keep it (AB6).
- Staging is unchanged (routes closed). Opening them needs A1/A2 (code delivery) and C1 (counsel's texts), then creating the Firestore database, the backend's access and the TTL policies. See list AB.
- Follow-up on 2026-12-18: the [Kalshi data-handling record](docs/partners/kalshi/data-handling-record.md) now lists the Kalshi-derived values these Firestore records will keep per user (practice trade prices, market results, an alert's last price), with open item 6: counsel confirms that is within the display licence before the routes open.

### Sprint 27 handover

- The owner asked for Sprint 27 on 2026-12-18. Backend only. The practice rules are now storage-free (`src/practice/rules.ts`); `SqlitePractice` and the new `FirestorePractice` both use them behind `PracticeService`.
- Firestore: `ledgers/{owner}` keeps the balance and journal sequence, with `journal` and `intents` under it; `holdings/{owner}:{ticker}` and `resolutions/{ticker}` are top level. Every request is one transaction that rechecks the session and account. Settlement pays 100 holdings per transaction and can be rerun to finish. Account deletion leaves an `erasures` marker and erases the ledger and holdings right after it commits.
- The practice suite runs on both stores. Staging is unchanged (routes closed). See list AB.

### Sprint 26 handover

- The owner approved Firestore on 2026-12-18 (launch decision A3), with the official `@google-cloud/firestore` package, three sprints for the move and the free local emulator for tests. Sprint 26 moves accounts, sessions, sign-in codes and consents; Sprint 27 the practice ledger; Sprint 28 watchlists, alerts, notifications and friends.
- Backend only. `src/accounts/repo.ts` is the storage interface the account routes use; the SQLite store keeps its SQL behind it (practice and engagement still run on SQLite), and `FirestoreAccountRepo` is the new store. Document IDs are keyed digests; tokens and codes are stored only as digests. Deletion removes the account, its contact entry, sessions, refresh tokens and pending codes in one transaction.
- The account suite runs on both stores. The backend `tool/check.sh` now starts the Firestore emulator and needs firebase-tools and Java 21 (`brew install openjdk@21`, installed on the owner's Mac; the system Java stays 17 for Android builds).
- Nothing changes on staging: the account routes stay closed (501). Opening them needs code delivery (A1, A2), counsel's texts (C1) and Sprints 27 and 28. That sprint creates the Firestore database, grants the backend access and adds the TTL policies. See list AB.

### Sprint 25 handover

- The Kalshi data-handling record showed the backend sent all 20 order book levels, with quantities, to the app. Our licence (Basic Display Tier, Level 1) covers top-of-book data only. The owner asked for the fix on 2026-12-18.
- The backend no longer calls Kalshi's order book at all. `GET /v1/markets/{ticker}/orderbook` sends exactly the ticker and the best Yes and No asks, taken unchanged from Kalshi's market record. The app's `Orderbook` lost its bid levels; no screen changes.
- Merged on 2026-12-18 in order: app #30 (the record), app #31, backend #11. App `main` 92e6498 and backend `main` fb21ccf have the same trees as the checked branches. Backend deployed to staging as revision `foresight-bff-00004-r59`. An app build from before this sprint still works with the new backend: it never used the levels.
- See list AA.

### Sprint 24 handover

- The owner asked on 2026-12-18 for a light and dark option in settings. Profile has a **Theme** row (after the app lock) that opens a dialog: Same as phone (the default), Light or Dark. It applies at once on every screen, the app lock included.
- Saved as `SecureKey.themeChoice` and read before the first frame, so the app never opens in the wrong theme. It's a device preference: `wipe()` on sign-out and account deletion keeps it (`SecureKey.keptOnSignOut`).
- `ForesightApp` takes the `ThemeService` and rebuilds with its `themeMode`; without one (most tests) it follows the phone. `DialogService.choose` is a new radio-button dialog for picking one of several values.
- Merged on 2026-12-18 as #28, right after #27; `main` c487b46 has the same tree as the checked branch. See list Z.

### Sprint 23 handover

- Merged on 2026-12-18 at the owner's request: app [#24](https://github.com/technamah-dev/foresight-app/pull/24) then [#25](https://github.com/technamah-dev/foresight-app/pull/25), backend [#10](https://github.com/technamah-dev/foresight-backend/pull/10), all with merge commits. App `main` is identical to the checked Sprint 23 branch.
- `AttributionNote` now always shows "Powered by Kalshi Research", unless `GET /config` sends other attribution text (Home, Markets and market detail read it). It's on every screen with Kalshi data: Home, Markets (above the list, since the list pages without end), market detail, trade sheet, Saved and Inbox, Portfolio, Position, order result and AI brief. The market chart is labelled "Price history".
- The chart card merges its children for screen readers, so the "Price history" label is its own heading node; otherwise it joins the chart's spoken description.
- Backend: `APP_ENV=prod` refuses to start unless `APP_CHECK_MODE=enforce`. `GET /v1/markets` has its own per-client limit, `MARKET_LIST_RATE_LIMIT_PER_MINUTE` (default 30, below the general 120). App Check is enforced on staging since 2026-12-18 (backend #12, version 2190269): requests without a valid token get 403. See list Y.

### Sprint 22 handover

- The owner approved the dark palette on 2026-12-17 from the design canvas "Foresight dark theme proposal" (Claude artifact). The tokens are `AppDarkColors` in `lib/app/theme/app_colors.dart`, listed in the [spec](docs/sprints/SPRINT22_SPEC.md). `AppTheme.dark` shares `_build` with the light theme, so only colours differ.
- The app follows the phone's dark-mode setting; there is no in-app switch. The brand panels (`Spotlight`) and the Foresight mark keep their light colours in both modes. Content inside a panel that is styled from the screen around it reads `Spotlight.colors`.
- Text on the Yes, No, Pro and warning fills is `onSecondary`/`onError`, not `onPrimary`: white in light mode, near-black on the lighter dark fills.
- `tool/check.sh` now runs `test/modules` a second time with `--dart-define=FORESIGHT_DARK=true`, so every screen's contrast, tap target and label checks also hold in dark. See list X for results.

### Sprint 21 handover

- Dev flavour only: staging and prod build none of it. `MockMarketPrices` holds each market's current Yes price, shared by the mock live prices and the mock API, so the list, detail, chart, order book and trade price agree. Each market has its own seeded history per range, ending at the live price.
- `MockPracticeState` starts from the portfolio, activity, alerts and limits fixtures. Orders fill at the live ask for the amount entered and change the balance, position and activity; closing sells at the bid. It refuses too little balance, a closed market and an amount below one contract, as the Sprint 4 spec does, and honours idempotency keys. Alerts and the session reminder read back. Signing out resets it.
- One position per market: buying the other side first sells the held one at its bid. The real backend may net them differently; this is a mock choice, not a product rule.
- To repeat the focused checks, run `flutter test --no-pub test/data/datasources/mock test/data/realtime`. `mock_trading_flow_test.dart` drives the mock API through the app's real API client and data sources. See list W for results.

### Sprint 20 handover

- `tool/check.sh`, quick and full, now fails if view models or repositories fall below 80% line coverage, as a group or file by file. So does the pre-push hook. The script is `tool/coverage_floor.dart`; it reads `coverage/lcov.info` and names each file below the floor.
- Before this sprint the referral repository was at 76.5%; its code replacement and sharing calls are now tested. Markets search no longer offers keyboard suggestions, like the other search fields.
- To repeat the focused checks, run `flutter test --no-pub test/tool test/data/repositories test/modules/markets`, then `dart run tool/coverage_floor.dart` after a full `flutter test --coverage`. See list V for results.

### Sprint 19 handover

- When another page is pushed over Home or Market detail, their live prices drop every ticker, so the socket unsubscribes, and polling stops. Going back subscribes again and reads the market once, so prices are current straight away.
- Portfolio, Position and the Trade sheet pause their refresh timers while covered. Going back reads once only if a full 15-second interval passed, so a quick look at another page costs no request.
- Dialogs, bottom sheets and snackbars don't count as covering. A `RouteObserver` for pages sits on the app's navigator, and `CoverListener` passes the events to each screen's view model.
- To repeat the focused checks, run `flutter test --no-pub test/core/utils test/data/realtime test/app/widgets/cover_listener_test.dart test/modules/home test/modules/market_detail test/modules/portfolio test/modules/position test/modules/trade_sheet test/flows/markets_flow_test.dart`. See list U for results.

### Sprint 18 handover

- A banner shows above every screen while the backend can't be reached: "You're offline. Some information may be out of date." It sits under the app lock. While it shows, the app checks `GET /config` every 15 seconds in the foreground, and Try again checks at once.
- The app decides it is offline only from how API requests end. A connection error or broken TLS handshake means offline, and any answer from the server, even an error status, means online. Timeouts change nothing. No package was added, and no extra traffic is sent while online.
- Activity, the watchlist, the inbox, the alert rules, Invite friends and Market alerts now keep what they show when a refresh fails, with "This may be out of date." and Try again. Activity, the alert rules, Invite friends and Market alerts gained pull to refresh. After a failed sharing change, Invite friends still reloads the whole screen, so a privacy setting is never shown from old data.
- Nothing is saved between launches. Saving Kalshi market data on the device is open question 23.
- To repeat the focused checks, run `flutter test --no-pub test/modules/offline test/core/network test/modules/activity test/modules/alerts test/modules/referral test/modules/market_alerts test/app/app_test.dart`. See list T for results.

### Sprint 17 handover

- Open Home → Watchlist after bookmarking a market. Search by title or ticker. The sort menu offers newest saved, oldest saved and alphabetical title order. The backend already returns the newest saves first.
- Search and sorting run on the loaded list. The app uses existing market titles as they arrive and falls back to tickers. The search text stays in memory on this screen. It is neither logged nor sent to a search service.
- Refreshing or returning from a market preserves both controls. Clear search or Show all saved markets resets the query. Removing the last saved market restores the original empty watchlist.
- To repeat the focused checks, run `flutter test --no-pub test/modules/alerts test/flows/engagement_flow_test.dart`. See list S for results.

### Sprint 16 handover

- Flutter serializes overlapping registration requests. A token refresh during a pending write triggers another permission and token check before sending the latest token.
- Backend [dcecd0b](https://github.com/technamah-dev/foresight-backend/commit/dcecd0b) stores the next attempt time and failure count in temporary SQLite. The [test delivery contract](https://github.com/technamah-dev/foresight-backend/blob/sprint-16-alert-retries/ENGAGEMENT.md#synthetic-delivery-retries-sprint-16) uses a fake clock and three attempts. Production limits and provider integration remain open.
- Run `tool/check.sh` in both sibling checkouts, then `flutter test --no-pub tool/accounts_loopback_test.dart` in the app. See list R for results.

### Sprint 15 handover

- The tested implementation commits are [app 4a45c9f](https://github.com/technamah-dev/foresight-app/commit/4a45c9f52b642e8c9c9396855f2adb6be9c3b8ad) and [backend e3fc471](https://github.com/technamah-dev/foresight-backend/commit/e3fc4712c1148b07822d47c307d3872cf78a42ff). This handover is a separate documentation change on the same app branch.
- Profile → Other sessions requests a fresh count. Confirmation ends every other sign-in while preserving this one. The count can include multiple sessions on one device. The server returns no device names, locations or session IDs.
- Both full checks passed. Flutter passed 2,086 tests plus two email and phone loopback journeys. The backend passed 127 tests with 96.54% line coverage. Android debug, iOS simulator, privacy manifest and dependency checks passed. Recheck the existing `freerasp` Kotlin warning before upgrading Flutter.
- To reproduce, use the matching branches in sibling checkouts. Run `tool/check.sh` in each repository and `flutter test --no-pub tool/accounts_loopback_test.dart` in the app. See [the backend session contract](https://github.com/technamah-dev/foresight-backend/blob/sprint-15-session-controls/ACCOUNTS.md#other-sessions-sprint-15) and [the privacy worksheet](docs/store/DATA_SAFETY.md).

### Infrastructure and release status

| Piece | State | Where |
| --- | --- | --- |
| Firebase | Projects and Android apps created | Google account `technamah.dev@gmail.com` |
| Backend (BFF) | **Deployed to Cloud Run staging** (`main` 8bad3f8, Sprints 8 to 16 merged 2026-12-17); market data works, the account, practice and engagement routes stay closed (501) until storage is approved | `technamah-dev/foresight-backend`, `main` |
| iOS | Postponed by the owner | n/a |

### Earlier sprint context

Sprint 7 (hardening and store prep) is in review as [draft PR #8](https://github.com/technamah-dev/foresight-app/pull/8) on `sprint-7-hardening` (cut from `sprint-6-phase2-shells`; spec `docs/sprints/SPRINT7_SPEC.md`, tasks in list I). Sprint 6 (Phase 2 shells) is done and in review as [PR #7](https://github.com/technamah-dev/foresight-app/pull/7) (`sprint-6-phase2-shells`, base `sprint-5-engagement`; spec `docs/sprints/SPRINT6_SPEC.md`, tasks in list H): non-working real-money screens behind the flag, built before Kalshi's TSV details at the owner's request. Sprint 5 (engagement) is done and in review as [PR #6](https://github.com/technamah-dev/foresight-app/pull/6) (`sprint-5-engagement`, base `sprint-4-trading`): Profile and settings, limits and session reminders, invite friends, the AI brief, alerts and push, and the Pro paywall. With the owner's OK, `firebase_messaging` and `purchases_flutter` are in the PR too (G11): push through FCM in staging and prod, and the Pro store through RevenueCat in an Android build given its key (S5-2). Kalshi's 10 Dec answers settle part of the TSV questions (S6-1 to S6-5); the reply drafted on 13 Dec for the owner to send asks about location checks and Kalshi's TSV integration docs (`docs/Foresight_Project_Context.md` §8 and §9.5). Sprint 4 is in review as [PR #5](https://github.com/technamah-dev/foresight-app/pull/5) (base `sprint-3-markets`). Sprint 3 is in review as [PR #4](https://github.com/technamah-dev/foresight-app/pull/4) (base `sprint-2-onboarding`), Sprint 2 as [PR #3](https://github.com/technamah-dev/foresight-app/pull/3), Sprint 1 as PR #2. The staging backend is deployed (markets and realtime; auth and practice are stubs).

### Sprint 0 (done)
- **Flavours** dev, staging and prod:

  | Flavour | Android application ID | Display name |
  | --- | --- | --- |
  | dev | `com.technamah.foresight.dev` | Foresight Dev |
  | staging | `com.technamah.foresight.staging` | Foresight Staging |
  | prod | `com.technamah.foresight` | Foresight |

  Android uses `productFlavors`. iOS schemes are generated by `tool/ios_flavors.rb`, and `--check` detects drift.
- **Core types:** `Result`, `ViewState`, `AppFailure` (nine cases), `Env.forFlavor`, `FeatureFlagService` with `RealMoneyGuard`, `SessionService`, `NavigationService`, `InitialBinding`, and `bootstrap` with a flavour-mismatch check.
- **Routing:** every Phase 1 route, with sprint placeholder screens and a not-found screen. The middlewares are Auth, Onboarding, Eligibility, FeatureFlag and Pro. A test proves no redirect loops.
- **Theme:** tokens from the context doc, plus type and spacing measured from the wireframes. A dark theme was added in Sprint 22.
- **Quality:** en_US translations and 233 tests. Verified running on an Android phone (dev flavour).

### Sprint 1 (in review, PR #2): what exists on `sprint-1-core-security`
- **Spec:** [`docs/sprints/SPRINT1_SPEC.md`](docs/sprints/SPRINT1_SPEC.md) is complete and binding. It holds:
  - The phase order: Phase 0 is integrator setup, Phase 1 is three owners in parallel, Phase 2 is wiring and the gate.
  - Every file with its owner.
  - Ten shared interface files, to be copied exactly as written.
  - Package versions and the test plan.
- **Verified package versions:**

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
  | fake_async (dev only) | ^1.3.3 |

  Logging and FLAG_SECURE use small in-house code, not packages.
- **Partially written, untested:**
  - Network: `lib/core/network/`, `lib/core/errors/app_exception.dart`, `lib/core/errors/error_mapper.dart`, and changes to `lib/core/services/session_service.dart`.
  - Device security: `lib/core/security/`, `lib/modules/app_lock/`, `lib/app/middlewares/screen_protection_middleware.dart`, and FLAG_SECURE changes in `MainActivity.kt` and both `styles.xml` files.
  - Logging and mocks: `lib/core/utils/logger.dart`, `lib/data/`.
  - Fakes and TLS fixtures in `test/helpers/`.
  - `android/app/src/{dev,staging,prod}/google-services.json`.
- **Why it doesn't compile:** Phase 0 never ran. The packages are not in `pubspec.yaml`, and the Google Services Gradle plugin is not applied. `flutter analyze` shows about 120 errors, mostly `package:dio` not found. The 233 Sprint 0 tests still pass.

### Firebase (done; free Spark plan, owner `technamah.dev@gmail.com`)

| Flavour | Project ID | Project number | Android app ID |
| --- | --- | --- | --- |
| dev | `foresight-tn-dev` | 677290994927 | `1:677290994927:android:2b58a833b5daa645b2bf1a` |
| staging | `foresight-tn-staging` | 585043261391 | `1:585043261391:android:69d5a44e23386dd0ebc4ba` |
| prod | `foresight-tn-prod` | 717764187036 | `1:717764187036:android:f7c7f04f1d1e54ee62ee59` |

The owner's Mac debug SHA-1 and SHA-256 are registered on dev and staging. No iOS apps yet, by decision.

### Backend (staging deployed): `technamah-dev/foresight-backend`
- **Stack:** Node.js 24, TypeScript and vitest, with a Dockerfile for Cloud Run.
- **Written:**
  - `/v1/health`.
  - Markets list, detail, orderbook and candles, proxied from the **Kalshi demo** host `https://external-api.demo.kalshi.co/trade-api/v2` (public endpoints, no keys). Responses are cached and limited by a token bucket.
  - A WebSocket feed and request signer, off by default (`REALTIME_ENABLED=false`) because Kalshi's socket needs keys.
  - An App Check verifier in monitor mode. Release clients require a token for HTTP and WebSocket requests as of I2. Server enforcement remains open.
  - 501 stubs for auth/OTP, region, points, orders, portfolio and Pro.
  - Tests and `tool/check.sh`.
  - `tool/deploy-staging.sh` and `tool/spki-pins.sh`. Neither has been run yet.
- **Hosting (deployed 2026-12-12):**
  - URL: `https://foresight-bff-775369890866.us-central1.run.app` (the older alias `https://foresight-bff-5gdwz7mlra-uc.a.run.app` also works). `GET /v1/health` is ok, and `GET /v1/markets` returns live Kalshi demo markets.
  - GCP project `foresight-tn-bff-staging` (number 775369890866), region `us-central1`, service `foresight-bff`, first revision `foresight-bff-00001-jgx` from commit `13295cd`.
  - Runs as `foresight-bff-run@foresight-tn-bff-staging.iam.gserviceaccount.com`, which has no roles.
  - Sizing: Cloud Run gen1 (gen2 needs at least 512 MiB), min 0 and max 2 instances, 1 CPU, 256 MiB, CPU throttling on.
  - Redeploy with `tool/deploy-staging.sh` from a clean `main`. It runs `tool/check.sh` first.
- **Billing:** account `017517-4E0C3E-BAD535` ("Firebase Payment", bills in INR) is linked. Budget `foresight-bff-staging (about 1 USD)` is ₹100 a month for this project only, with alerts at 50%, 90% and 100% of spend and at 100% of forecast spend. A budget only alerts; it never stops spending. The max of 2 instances is what bounds the cost.
- **Certificate chain** (2026-12-12), from `tool/spki-pins.sh`:
  - Leaf `*.a.run.app`, issued by WE2, expires 26 Jan 2027: `sha256//S4PwLAS2/Zannakss6pyquoeYIjpGlfmwRhSJ7Yzqk=`.
  - Intermediate WE2 (Google Trust Services), expires 2029: `sha256/vh78KSg1Ry4NaqGDV10w/cTb9VH3BQUZoCWNa93W/EY=`.
  - GTS Root R4, cross-signed by GlobalSign Root CA: `sha256/mEflZT5enoR1FuXLgYYGqnVEoZvmf9c2bVBpiOjYQ0c=`.
  - These are not in the app: see open question 11.

---

## 5. Task list (do the first unchecked one, in order)

### A. Finish Sprint 1 (branch `sprint-1-core-security`)
- [x] **A1. Phase 0 from `docs/sprints/SPRINT1_SPEC.md`:** done 2026-12-11. Packages locked at the spec's versions, plugin 4.4.4 applied, keys and `NSFaceIDUsageDescription` added, the ten contract files verified against the spec, and the WIP files' 43 lint infos fixed (private named initializing formals; public parameter names unchanged).
  - Add the packages above with `flutter pub add`.
  - Apply the Google Services Gradle plugin (version per the spec).
  - Add the spec's translation keys.
  - Make sure the ten shared interface files match the spec exactly.
- [x] **A2. Finish the "network" owner's files.** Done 2026-12-11: `DioApiClient`, `DioAuthTokenApi`, `FlutterSecureStorageService`, `SecureSessionService` (single-flight refresh, a sign-out during a refresh cannot sign back in, logout waits at most 5 s) and every network test. A wrong certificate is rejected before any request byte (local TLS test). Line coverage: `core/network` 99.6%, `core/errors` 100%.
  - API client (dio) with interceptors: auth header, single-flight token refresh, retry with backoff, and `ErrorMapper` → `AppFailure`.
  - Configuration-driven certificate pinning. It is enforced for staging and prod once pins exist, and a test proves a wrong certificate is rejected.
  - Secure storage wrapper, and the real `SessionService` with secure token persistence and refresh.
- [x] **A3. Finish the "device" owner's files.** Done 2026-12-11: every device test (App Check, RASP, screen protection service, widget and middleware, biometrics, app lock service, view model and view, privacy cover). Fixes found on the way: the app now locks in the same instant it resumes after the timeout (no frame of content first) and lifts the lock again if the device can no longer authenticate; a pause while locked (the Android passcode screen) starts no timer; the lock screen drops a stale error when the lock lifts by itself. Coverage: `modules/app_lock` 100%; the device files are fully covered except the two platform one-liner gateways (App Check, freeRASP) and the privacy cover's `detached` branch.
  - App Check service: Android only. It is safely disabled on iOS and wherever Firebase is not configured.
  - RASP service (freeRASP). It reports "not configured" until the owner accepts its terms (see open questions).
  - Screen protection (FLAG_SECURE on sensitive routes).
  - Biometric lock with relock on resume.
- [x] **A4. Finish the "data" owner's files.** Done 2026-12-11: `MockApiInterceptor` (last interceptor; answers pass through the real interceptors; nothing leaves the device), the 19 fixtures of spec 4.3.5 with a contract test (fields, types, price and candle invariants, position and order arithmetic, sample-only data, real money off), and tests for the redactor, logger, log interceptor, fixture loader and routes. Fixes: the redactor now masks pairs inside nested JSON objects in free text; a malformed `%` escape in a request path no longer makes the log or mock interceptor throw. Routes gained `pages` (cursor paging) and `substituteQuery` (candles `range`). Coverage: `lib/data` and the logging files 100%.
  - Logger with redaction of tokens, emails, phones and IDs. Never log personal data.
  - Mock data sources and JSON fixtures shaped like build prompt §7, served when `Env.useMockData` is true (the dev flavour).
- [x] **A5. Phase 2 wiring.** Done 2026-12-11: `Env` gained pinning, App Check, RASP and the 5-minute app-lock timeout; `DefaultAppStartup` builds every service in the spec's order (Firebase on Android only, so iOS still starts with App Check off); `bootstrap` runs it before `runApp`; `InitialBinding` registers everything permanently (one session under `SessionManager` and `SessionService`); an expired session returns to Welcome; the privacy cover and app lock sit above the navigator; the trade sheet, profile and account deletion block screenshots. In dev the mock interceptor ends both Dio chains, so token refresh is mocked too. README has the Firebase, App Check, RASP, pinning, mock data and app lock sections. 700 tests pass; `lib/app/startup`, bindings, bootstrap, routes and `lib/core/config` are 100% covered.
  - Add the new services to `InitialBinding` and `bootstrap`, including platform-safe `Firebase.initializeApp` (Android only for now; the iOS app must still start).
  - Update the README.
- [x] **A6.** Done 2026-12-11: `tool/check.sh` ended with `All checks passed.` (700 tests; the OSV scan was skipped because `osv-scanner` is not installed), and the staging and prod debug APKs built. No Android phone was connected, so the dev build ran on the Pixel 8 API 36 emulator (Android 16) instead: it starts on the Welcome placeholder, Firebase initializes and there are no Flutter errors. The run on the physical phone is still for the owner. The iOS build's two generated `Package.resolved` files are committed, as the spec says. `tool/check.sh` passes, and the staging and prod Android debug builds also pass:
  ```bash
  flutter build apk --debug --flavor staging -t lib/main_staging.dart
  flutter build apk --debug --flavor prod -t lib/main_prod.dart
  ```
  Then run on the Android phone (dev) and check that the app still starts.
- [x] **A7.** Done 2026-12-12. An independent review against build prompt §3 and §9 found two Medium issues. Both are fixed, with tests that fail on the old code:
  - **Sign-out could be undone.** A token refresh that started while the logout call ran could write fresh tokens back after sign-out. `SecureSessionService.signOut` now ends the session before its first `await`. A refresh whose session ended while it was saving deletes what it wrote.
  - **The app lock could be skipped by moving the date back.** It also reads the boot clock now (`lib/core/security/boot_clock.dart`, `dart:ffi`, no new package; checked on the emulator against `/proc/uptime`), and a wall clock that runs backwards locks.
  - Nothing else met the bar: pinning, refresh, logging and redaction, the dev-only mock layer and the Android config were checked.
  - Follow-up completed in I2. The lock now handles Android Back through a `WidgetsBindingObserver` before the navigator can pop the hidden route.
  - `tool/check.sh` ended with `All checks passed.` (715 tests).
- [x] **A8.** Done 2026-12-12: [PR #2](https://github.com/technamah-dev/foresight-app/pull/2) "Sprint 1: core and security" is open. `main` was merged into the branch first: both had added this file, and the branch's copy, which already held `main`'s text, was kept. The merged code is identical to the commit that passed `tool/check.sh` (715 tests). Waiting for the owner's review.

### B. Backend staging deploy (repo `foresight-backend`; can run in parallel with A)
- [x] **B1.** Done 2026-12-12: `tool/check.sh` passes on `main` as committed (79 tests, 91.6% of lines covered; OSV scan skipped, `osv-scanner` not installed). Nothing needed changing, and `main` was already pushed.
- [x] **B2.** Done 2026-12-12 (approved again by the owner that day): project `foresight-tn-bff-staging` created, billing linked, a ₹100-a-month budget with alerts, the Run, Cloud Build, Artifact Registry, IAM and Budgets APIs enabled, and the run service account created. Details are in section 4.
- [x] **B3.** Done 2026-12-12: deployed. The deploy script now uses Cloud Run gen1, because gen2 rejects 256 MiB. `GET /v1/health` is ok, and `GET /v1/markets` returns live Kalshi demo markets.
- [x] **B4.** Done 2026-12-12: the chain and its pins are in section 4.
- [x] **B5.** Done 2026-12-12 on the Sprint 1 branch: every flavour's `Env` points at the staging URL, and dev keeps mock data. The pins are **not** enforced, a deliberate change from the task: Google replaces the Cloud Run leaf key on its own schedule (the current leaf expires 26 Jan 2027), and the pinner only checks the leaf, so a leaf pin would cut the app off. See open question 11.
- [x] **B6.** Done 2026-12-12: this file has the URL, project, budget and chain.

**Resume here (2026-12-17).** Review [Sprint 17 app changes](https://github.com/technamah-dev/foresight-app/pulls?q=is%3Apr+head%3Asprint-17-watchlist-search) after Sprint 16. See list S. The backend has no Sprint 17 changes.

Review [Sprint 16 app changes](https://github.com/technamah-dev/foresight-app/pull/17) and [backend PR #9](https://github.com/technamah-dev/foresight-backend/pull/9) after Sprint 15. Both target `sprint-15-session-controls`. See list R for the local retry and registration checks.

Review [app PR #16](https://github.com/technamah-dev/foresight-app/pull/16) and [backend PR #8](https://github.com/technamah-dev/foresight-backend/pull/8) after Sprint 14. Both target `sprint-14-invite-controls`. Profile → Other sessions checks the count and offers to end all other sign-ins. See list Q. Synthetic sessions only. Production authorization and session policy remain open.

Review [Sprint 14 app changes](https://github.com/technamah-dev/foresight-app/pull/15) and [backend PR #7](https://github.com/technamah-dev/foresight-backend/pull/7) after Sprint 13. Both target `sprint-13-leaderboard-privacy`. Portfolio → Invite friends → Replace code invalidates the old code after confirmation. Existing links and score sharing stay unchanged. See list P. Only synthetic local accounts were tested.

Review [Sprint 13 app changes](https://github.com/technamah-dev/foresight-app/pull/14) and [backend PR #6](https://github.com/technamah-dev/foresight-backend/pull/6) after Sprint 12. Both target `sprint-12-notification-controls`. In Portfolio → Invite friends, sharing starts off. Both friends must enable it to compare scores. Refresh to see changes from another account. See list O. Local synthetic accounts only.

Review [Sprint 12 app changes](https://github.com/technamah-dev/foresight-app/pull/13) and [backend PR #5](https://github.com/technamah-dev/foresight-backend/pull/5) after Sprint 11. Both target `sprint-11-saved-pro`. Open Notifications from Home to pause push across devices, filter unread notices or mark the loaded list as read. See list N. Delivery remains local and synthetic.

Review [Sprint 11 app changes](https://github.com/technamah-dev/foresight-app/pull/12) and [backend PR #4](https://github.com/technamah-dev/foresight-backend/pull/4) after Sprint 10. Both target `sprint-10-engagement`. Home opens Watchlist and Notifications. Market detail handles saving. Local tests inject subscription events and a sample CPI brief. No deployment, live billing, AI generation or push delivery. See list M and open item 22.

Review [Sprint 10 app changes](https://github.com/technamah-dev/foresight-app/pull/11) and [backend PR #3](https://github.com/technamah-dev/foresight-backend/pull/3) after Sprint 9. Both target `sprint-9-practice`. Only synthetic events and local notifications were exercised. S5-6 and [external decisions](docs/sprints/SPRINT10_SPEC.md#external-decisions) remain open. K0–K6 cover local practice integration. Review [the app branch](https://github.com/technamah-dev/foresight-app/pull/10) and [backend PR #2](https://github.com/technamah-dev/foresight-backend/pull/2) in stack order. Both Sprint 9 branches target `sprint-8-auth-accounts`. Review Sprint 8 first ([app #9](https://github.com/technamah-dev/foresight-app/pull/9), [backend #1](https://github.com/technamah-dev/foresight-backend/pull/1)). The five practice endpoints run only with local accounts and synthetic books. Normal service entry points still use stubs. See S8-1 through S8-5 and the Sprint 9 release boundaries before external integration. The owner approved temporary SQLite and provisional sessions and deletion only for local tests. No live delivery, provisioning or deployment. Sprint 7 tasks I0–I7 are complete. [draft PR #8](https://github.com/technamah-dev/foresight-app/pull/8) targets `sprint-6-phase2-shells`. Await owner review in stack order. Production and store submission remain on hold. Sprint 6 (Phase 2 shells) is in review as [PR #7](https://github.com/technamah-dev/foresight-app/pull/7) (base `sprint-5-engagement`). The owner asked for the shells before Kalshi's TSV details, so every Kalshi, legal, price or fee detail stays `[TODO: ...]`; Kalshi answered part of the questions (S6-1 to S6-5) on 10 Dec, the reply drafted on 13 Dec for the owner to send asks about location checks and the TSV integration docs (`docs/Foresight_Project_Context.md` §9.5), and the answers fill in the shells. Nothing in Sprint 6 moves money, collects identity data or calls Kalshi. Sprint 5 is in review as [PR #6](https://github.com/technamah-dev/foresight-app/pull/6) (base `sprint-4-trading`) with `firebase_messaging` and `purchases_flutter` (G11); the RevenueCat project, products, prices and keys wait for S5-2, and the backend's alert checks and pushes for S5-1. Never merge the PRs. Prices, legal text and the Pro offer stay `[TODO: ...]` until the owner gives them.

Sprint 4 lessons for later sprints:
- A view model with a periodic timer outlives the tree in widget tests that `Get.put` it: close it at the end of each test (`pageTest` / `sheetTest`). Pages opened through routes are closed with the tree.
- The dev mock serves one position per market: the open sample for any ticker, a settled one per `MockRoutes.settledPositions`. Every ticker in the practice fixtures needs a market detail fixture (the contract test checks it).

Sprint 3 lessons for later sprints:
- get 4.7.3 closes the new page's view model when a route replaces a stack that still holds its own page. Never `offAllNamed` to a page already in the stack (use `NavigationService.backToRoot`). Two pages of the same view model type on one stack also share one view model, so a Market detail on top of another needs per-route tags first (Sprint 5 alerts deep links).
- Widget tests: finders skip off-stage widgets; in long lists scroll with `scrollUntilVisible` and pump after it (it jumps the item to the top without a layout); a list scrolled down no longer builds its top rows; a tick from the fake realtime needs two pumps; pump a pending debounce before a test ends.
- Call `expectAccessibleScreen(tester)` from `test/helpers/screen_harness.dart` on new screens and after scrolling to important actions. Keep the separate 200% text layout checks.

E4 notes, decided before the context was compacted:
- The wireframe frame (`https://8cdd454b-5d2b-4fe5-9ffb-6ac5502ca05a.frame.claudeusercontent.com/_f/current/`) now asks for a claude.ai sign-in, and `read_artifact` says "not found". Build from the tokens and type scale already measured from it (`lib/app/theme/`) and the screen list in the context file §6, and ask the owner to sign in to claude.ai in the browser pane so the screens can be compared later (open question 15).
- Prices (S3-1, until answered): a pill reads "Yes 41" / "No 59", a whole number with no currency symbol, from one formatter (`Formatters.price`, = `Price.percent`), so the unit changes in one place. The chance reads "42%". The change is "▲ 3" / "▼ 3" with a semantics label in words ("Up 3 percentage points"), never colour alone.
- Widgets in `lib/app/widgets/`: `PricePill` (display only, `MarketSide` yes/no, badge style on the side's container colours, "Yes –" when there is no price), `MarketCard` (category, title, chance and change, both pills, volume "18.3K traded", "Closes Jan 13, 2027", a status label when not open; `featured` variant for Home; one merged button semantics label; `Wrap` so 200% text never overflows), `CategoryChips` (All plus the four categories, `ChoiceChip`, no checkmark), `AppNavigationBar` (`AppTab` home, markets, portfolio, profile; Material `NavigationBar`; text scaling clamped to 1.3 so labels fit; reports only a change of tab), `ProbabilityChart` (CustomPainter, auto-scaled y with at least a 10-point span, top and bottom labels, semantics summary "Chance over the last week: 38% to 43%", empty state under two points) plus `ChartRangeTabs` (`SegmentedButton` 1D/1W/1M/All), `StaleDataBanner` (warning colours, live region, optional Retry), `EmptyView` in `state_views.dart`, and `AttributionNote` (shows the config's `attributionText`, nothing when absent). Goldens for `MarketCard`, `PricePill` and `ProbabilityChart`.
- E5 notes: the BFF filters one upstream page at a time, so a filtered page can be empty with `nextCursor` set: load on by itself up to 5 pages, then a "Load more" row. Keep live tickers few (Home: featured and trending, 6; Market detail: 1); the BFF allows 50 per socket.
- Gotchas met in E3: awaiting `StreamSubscription.cancel()` inside `fakeAsync` or `testWidgets` can stall (its future belongs to the root zone), so `dispose()` methods close streams first and never wait on a cancel. zsh does not split `$var` in `kill $pids`.

Inter is now bundled with owner approval (16 December). The backend does not implement the Sprint 2 contract yet (spec §3): staging builds will fail onboarding until it does; dev uses the mock API.

### D. Sprint 2, onboarding (branch `sprint-2-onboarding`; the spec is the contract)
Work through these in order. Commit and push after each, with `tool/check.sh` passing. Update this list as you go. Owner's standing instruction (2026-12-12): keep going until the app is complete; before a usage limit hits (about 95%), write the state here, commit and push.
- [x] **D0.** Spec: `docs/sprints/SPRINT2_SPEC.md` (committed 2026-12-12).
- [x] **D1.** Core: `Validators`, `DialogService`, `AnalyticsService`, with tests (commit `b0e67b5`, 20 tests).
- [x] **D2.** (commit `2010751`; `OnboardingFlow` too) Data: models, remote data sources, repositories with caches, the new fixture (`account/consents.json`) and the fixture changes, mock routes (`PATCH /me`, `POST /me/consents`, `DELETE /me`); update `fixtures_contract_test.dart`; tests.
- [x] **D3.** (commit `6104e15`) `OnboardingFlow` and the launch module, which becomes the initial route; keep `redirect_walk_test.dart` passing; tests.
- [x] **D4.** Shared widgets with widget tests and goldens (`test/app/widgets/goldens/`, updated to bundled Inter in the December redesign) (commit `beabe29`).
- [x] **D5.** Welcome, Sign up and OTP: modules (`6104e15`), view model and screen tests (`beabe29`).
- [x] **D6.** Region check, Age and risk and Account deletion: modules (`6104e15`), tests (`beabe29`). Deletion also asks for biometrics or the passcode (build prompt §9). Server step-up (a fresh code) before deletion moves to Sprint 5 with contact-detail changes: it needs a backend contract.
- [x] **D7.** Wiring, translations, the whole-flow test (`test/flows/onboarding_flow_test.dart`), the translation-key test, the README (Onboarding section, folder structure, goldens) and the spec notes (deletion biometrics; step-up moved to Sprint 5; Launch also follows a verified code; replace-all navigation is not awaited).
- [x] **D8.** Full `tool/check.sh`: All checks passed (927 tests). Coverage: view models, the onboarding flow, data sources and models 100%, repositories 100%, all of `lib/` 99.3%. Security review of the Sprint 2 diff: no findings (no logging of bodies or personal data, parse errors name fields only, sensitive fields without suggestions or autocorrect, no deep links, deletion behind tick, dialog and biometrics, caches cleared on every session change). PR "Sprint 2: onboarding" opened with base `sprint-1-core-security`.

### E. Sprint 3, markets (branch `sprint-3-markets`; the spec is the contract)
Work through these in order. Commit and push after each, with `tool/check.sh` passing. Update this list as you go. The same standing instruction applies: keep going; checkpoint here before a usage limit.
- [x] **E0.** Spec: `docs/sprints/SPRINT3_SPEC.md` (2026-12-12). It follows the staging BFF's responses, which differ from the Sprint 1 market fixtures: E1 rewrites those fixtures.
- [x] **E1.** Models and parsing: `Price` (exact ten-thousandths), `MarketSummary`, `MarketDetail`, `MarketStatus`, `SettlementSource`, `MarketQuery`, `MarketPage`, `Candle`, `CandleRange`, `CandleSeries`, `MarketTick`; `NotFoundFailure` (404, `failure.not_found`); `Validators.isMarketTicker`; formatters; the `marketSort` flag and the config's `attributionText`. Rewrite the markets fixtures in the BFF's shapes, with their contract test. Tests. Done: the fixtures follow the BFF, and the app's parsers are checked against them.
- [x] **E2.** Data: `MarketsRemoteDataSource`, `MarketRepository` and its implementation (caches), `Discover.from`, the mock routes (filter by `category` and `q`, `nextCursor` paging, candles by `range`). Tests. Done: every new file is at 100% line coverage.
- [x] **E3.** Realtime: add `web_socket_channel ^3.0.3`; throttle, backoff, messages, `WebSocketRealtimeService` (pinned client, headers, reference-counted subscriptions, reconnect, close in the background), `MockRealtimeService`; register by flavour. Tests with a fake channel and fake_async. Done: the services are in `data/realtime/` (they stream a data model); a real local socket server tests the connector; 100% line coverage.
- [x] **E4.** Shared widgets: `MarketCard`, `PricePill`, `CategoryChips`, `AppNavigationBar`, `ProbabilityChart`, `StaleDataBanner`, `EmptyView`, with goldens. First look at the wireframe for Home, Markets and Market detail (the design canvas linked in section 6 of the context file; read it with the web-fetch agent or the browser pane), and settle the price display (S3-1).
- [x] **E5.** Home and Markets: modules, view model tests, and every screen state at 100% and 200% text.
- [x] **E6.** Market detail: module and tests (chart ranges, ticks, polling while realtime is not live, invalid ticker, Pro teaser).
- [x] **E7.** Wiring: routes, bindings, translations, analytics events; the flow test; README.
- [x] **E8.** Full `tool/check.sh`, coverage, security review, then the PR "Sprint 3: markets" with base `sprint-2-onboarding`. Update this file. Done: PR #4.

### F. Sprint 4 tasks (practice trading; spec `docs/sprints/SPRINT4_SPEC.md`)
- [x] **F0.** Branch `sprint-4-trading` and the spec.
- [x] **F1.** Models: `Points` (with `toJson`), `Orderbook`/`OrderbookLevel`, and in `practice.dart` `OrderRequest`, `OrderEstimate` (whole contracts at the ask, cost rounded up, never above the amount), `OrderFill`, `PracticePosition`, `ClosedPosition`, `Brier`, `ForecastScore`, `Portfolio` (rejects any unit but `practice_points`), `ActivityItem`, `ActivityPage`; `MarketSide.fromJson`, `JsonReader.requiredTimestamp`. Fixtures: activity types are buy, sell, payout and grant, and the activity adds up to the portfolio balance (9979.60); the portfolio has a settled position and a Brier score that matches it. Decision recorded in spec §3: closed and settled positions carry the server's `realizedPnl`, and fields that don't apply are null. Every new model file is at 100% line coverage.
- [x] **F2.** Data layer: `orderbook(ticker)` in the markets data source and repository (never cached); `PracticeRemoteDataSource` (checks the ticker, a positive amount and a UUID v4 key before sending; a fill, position or close about another market or side is malformed); `TradingRepository` with `PracticeTradingRepository` (no position is `Ok(null)`, no caching) and the `KalshiTsvTradingRepository` stub (never registered); `IdempotencyKeys` (`lib/core/utils/idempotency.dart`; the view model keeps one key per intent, F4); 409 codes `insufficient_balance`, `market_closed` and `no_liquidity` map to `TradeRejectedException` → `TradeRejectedFailure` (its own message key each; any other 409 stays unknown); the mock order route echoes the request's ticker and side (`MockRoute.echoRequest`); `TradingRepository` registered in `DataLayer`. `FakeMarketRepository` gained `orderbook`, `RecordingApiClient` records the idempotency key. Every new file is at 100% line coverage.
- [x] **F3.** Shared widgets in `lib/app/widgets/`: `PointsText` ("10,000 points", "1 point"; `.change` shows "▲ 20 points" / "▼ 21 points" and reads "Up 20 points" / "Down 21 points", never colour alone; static `amount` and `label` for view models), `SideToggle` (`SegmentedButton`, Yes/No on the side's colours with a check mark, 48 px tall, 16 bold labels so the No pair counts as large text for contrast; reports only a change), `TradeSummary` (shares, max payout, max loss, fee; `.estimate` adds "Estimates at the current price. The final fill decides.", `.fill` for the order result; each row one semantics node). `Formatters.points` (separators, two places only when needed) and `Formatters.count`. Goldens `trade_summary.png` and `side_toggle_points.png`; tests at 200% text and the guidelines.
- [x] **F4.** Trade sheet (`lib/modules/trade_sheet/`): binding (ticker checked, side from the arguments, Yes by default), view model and view. One idempotency key per intent: reused after a failure that may not have reached the server, new after a changed amount or side, a success, or a definite refusal (`TradeRejectedFailure`, `ValidationFailure`). The ask is read from the orderbook on open and every 15 s (a failed read keeps the last ask and shows the stale banner); `TradeBlock` says why Confirm is off (market closed, no price, too little for one share, more than the balance). Refusals: insufficient balance reloads the balance, no liquidity the ask, market closed the market past the cache. Success replaces the sheet with the order result (`NavigationService.offNamed`, new). Analytics: `TradeSheetOpened`, `PracticeOrderPlaced` (plus `PositionClosed` and `PortfolioViewed` for F5 and F6). Late answers and answers after close are dropped; `onReady` after close starts nothing. `test/helpers/fake_trading_repository.dart` (with `sampleFill`, `samplePortfolio`, `samplePosition`). View model and binding 100% covered; view tests at 100% and 200% text and the guidelines. View tests close the view model in `sheetTest`, because its timer would outlive the tree; the amount field has its own Scrollable, so tests scroll the `ListView`'s.
- [x] **F5.** Order result (`lib/modules/order_result/`): the fill's side, shares, average price, cost, max payout, fee and time, the market title (the ticker until it loads); "View position" goes back to the position when it is open below (after Buy more), else replaces the page; "Done" goes back; without a fill it goes to the portfolio. Position (`lib/modules/position/`): side, shares, average and current price, value, P/L in words ("Up 1 point"), max payout, opened date; refreshes on open, on pull and every 15 s while open (a failed refresh keeps it and shows the stale banner); "Sell early" asks with the server's last value (`DialogService.confirm` gained `messageParams`), then closes with one idempotency key per sale (kept after a failure that may not have reached the server; new after a refusal, which also rereads the position, or after Buy more) and shows the sale's realized P/L; "Buy more" opens the trade sheet on the side and rereads the position on return; no position or a closed one links to the market; a settled one gives way to the payout (`offNamed`). Late answers and answers after close are dropped. New: `NavigationService.backTo` with the `RouteStack` observer (registered in `ForesightApp`), because two pages of one view model type on a stack share one view model; Market detail and the trade sheet now go back to Markets when it is open. `Routes.positionOf`/`payoutOf`. Shared widgets: `DetailCard` (label/value rows; `TradeSummary` now uses it, golden unchanged), `FailureNote` (from the trade sheet), `PointsText.changeText`, `SideToggle.label`. Every new file 100% covered (const constructors aside); views at 100% and 200% text with the guidelines.
- [x] **F6.** Payout (`lib/modules/payout/`): result, side, shares, payout, cost and realized P/L in words, whether the forecast was right; a position not settled yet (or sold early) shows on the position page instead (`backTo`, else `offNamed`); none shows "No position" and View market. Portfolio (`lib/modules/portfolio/`, a tab with `AppNavigationBar`): the practice balance with the practice note, the open positions' value and the forecast score (Brier to two places, "Lower is better. Based on N resolved forecasts.", "—" read as "No score yet" until one resolves), the Activity link, Open/Settled as a `SegmentedButton`, position tiles (one button each: title, side and shares, value and P/L, or result and realized P/L) that open the position or the payout and reread the portfolio on return, empty lists with Browse markets; refreshes on open, on pull and every 15 s; `PortfolioViewed` once. Activity (`lib/modules/activity/`): the statements row, items by day in the device's time zone (bought/sold with shares and price, payout, starting points; the balance change in words), "Load more" while there is a cursor, repeats across pages dropped, a failed page shown with `FailureNote` and tried again. Shared: `MarketTitles` (`lib/app/market_titles.dart`: titles for tickers, read once each through the market cache, the ticker until then) and `Formatters.time`. Every new file 100% covered (const constructors aside); views at 100% and 200% text with the guidelines.
- [x] **F7.** Wiring: the six routes are real in `app_pages.dart` (`app_pages_test` lists them as screens), so the Portfolio tab and Buy Yes/No open the real screens. GetX closes the view model of a page that replaces a page of the same route (the page never loads), so the app never opens a page over itself (`NavigationService.backTo`) and the landing walk in `app_pages_navigation_test` steps aside to not-found first; an order result opened without a fill lands on the portfolio. `test/flows/trading_flow_test.dart` (shared start in `test/helpers/flow_harness.dart`, also used by the markets flow, which now opens the real trade sheet) walks Market detail → Buy Yes → 50 points → order result → position → sell early → Portfolio tab → a settled payout → Activity, and checks the events `market_viewed`, `trade_sheet_opened`, `practice_order_placed`, `position_closed`, `portfolio_viewed`. The dev mock now answers the settled sample's position (`practice/position_settled.json`) and detail (`markets/detail/SAMPLE-GDP-26Q3.json`), with contract tests. README has a "Practice trading" section.
- [x] **F8.** Full check, coverage, security review, then the PR "Sprint 4: practice trading" with base `sprint-3-markets`. Update this file. Done: PR #5. Full check: All checks passed (1,599 tests). Coverage: 99.23% of `lib/` lines; in the files Sprint 4 added or changed only const constructors are not run, plus GetX's no-navigator fallback in `navigation_service.dart` (Sprint 3). Security review by hand, without the skill's subagents: no findings (tickers validated in models, bindings and data sources; idempotency keys checked before sending and masked in logs; refusals show the app's own messages; analytics without amounts; the Phase 2 stub never registered; mocks dev-only).

### G. Sprint 5 tasks (engagement; spec `docs/sprints/SPRINT5_SPEC.md`)
- [x] **G0.** Branch `sprint-5-engagement` and the spec.
- [x] **G1.** Models and fixtures. `alert.dart`: `AlertType` (`standard`, `isCustom`), `Alert` (`isId`: the id goes into a path), `NewAlert` (`isValid`, `toJson`). `ai_brief.dart`: `KeyDate` (a calendar day at midnight UTC), `BriefSource` (https with a host and no user info; shown by host), `AiBrief` (rejected without its disclaimer or summary). `referrals.dart`: `ReferralCode.normalize`, `ReferralSummary` (`joinedCount`, the server's reward note), `LeaderboardEntry` (rank and Brier together), `Leaderboard` (ranked by rank, then the unranked; at most one "you"; `isAlone`). `limits.dart`: options ascending from 1 minute to a day, the reminder one of them, `reminderBody`. `pro_offer.dart`: `ProOffer.listed` keeps the first package per plan whose product `/config` lists. `Account` gains `id` (opaque, checked), `displayName`, `email`, `phone`, `region` and `copyWith(displayName:)`; `DisplayName.normalize` (2 to 30 characters, no control or direction characters). `AppConfig.proProductIds`, `LegalDisclosures.subscriptionTerms`, `Price.toJson`, `JsonReader.list`. Fixtures `alerts/list.json`, `alerts/created.json`, `ai_brief/brief.json`, `referrals/summary.json`, `referrals/leaderboard.json`, `limits/limits.json` (registered for the dev flavour in `pubspec.yaml`); the config lists two sample Pro products and the terms placeholder. Mock routes for every Sprint 5 endpoint; `MockRoute.echoRequest` now echoes any scalar the request carries, null included; `ApiEndpoints.alert(id)` and `redeemReferral`. Contract tests: 28 fixtures; the user's leaderboard row matches the account and the portfolio score. Spec change: `GET /referrals` has no `invitedCount` (only joins can be counted). Every new file at 100% line coverage.
- [x] **G2.** Data layer. `AlertsRemoteDataSource`: alerts; a new alert is checked before sending and the answer must be that alert; delete by a checked id (a 404 counts as deleted); `POST /devices` with a checked token. `AiBriefRemoteDataSource` (the answer must be about the ticker asked), `ReferralsRemoteDataSource` (redeems a valid code only), `LimitsRemoteDataSource` (1 to 1,440 minutes or off; the answer must hold what was saved), `AccountRemoteDataSource.updateDisplayName` (sends the normalized name). Repository interfaces in `lib/data/repositories/`, impls in `impl/engagement_repositories.dart` (no caching); `AccountRepository.updateDisplayName` updates the kept account. Errors: 403 `pro_required` → `ProRequiredException` → `ProRequiredFailure`; the `Refusal` enum (409 `alert_exists`, `alert_limit`, `already_redeemed`, `own_code`; 400 `invalid_code`, `invalid_display_name`) → `RefusedException` → `RefusedFailure` with the key `failure.<code>` (each translated); any other 400 stays a validation error. `DevicePlatform` and `PushToken` in `lib/data/models/device.dart`; the redactor already masks `token` keys. The four repositories are registered in `DataLayer`. Fakes: `test/helpers/fake_engagement_repositories.dart`. The dev-only mock Pro state moved to G8, beside the mock store. Every new file at 100% line coverage.
- [x] **G3.** Profile and settings: `lib/modules/profile/` (view model, view, binding). The name, the email or phone and the region; editing the name through the new `DialogService.prompt` (checked with `DisplayName.normalize` first; a server refusal shows its own message); "Pro is on" or Get Pro (opens `/pro` with `PaywallSource.profile`, in `lib/modules/pro/paywall_source.dart`); Alerts, Invite friends, Session reminders and Delete account links; the App lock switch, shown only when biometrics are available and changed only after the fingerprint, face or passcode check either way; Sign out and Sign out of all devices, each confirmed, then Welcome. The route goes live in G9. Changing the email or phone waits for a backend contract (S5-7). 31 tests; the new files at 100% line coverage.
- [x] **G4.** Limits and session reminders. `lib/app/startup/session_reminder_service.dart` (beside the session expiry listener, since `core/` imports no repositories or routes): `TimedSessionReminderService` counts foreground time while signed in (from sign-in, or from launch with a restored session), pauses in the background, starts again after 30 minutes away, and every chosen number of minutes shows a dialog ("Time check": how long, with OK and Session reminders, which opens `/limits`), tracking `SessionReminderShown`. It reads `GET /limits` at each start, drops answers that arrive after sign-out, never stacks reminders or repeats one, and is registered in `InitialBinding`. `lib/modules/limits/`: Off or the server's options as radio buttons, saved with `PUT /limits`, which also updates the running reminder; the title is now "Limits". All eight Sprint 5 analytics events are in `analytics_service.dart`. 36 tests (the service with fake time); the new files at 100% line coverage.
- [x] **G5.** Invite friends: `lib/modules/referral/` (view model, view, binding). The code with Copy (Flutter's `Clipboard`; analytics `InviteCodeCopied` never carries the code), how many friends joined, the server's reward note as plain text when sent, "Have a friend's code?" with a field and Redeem (checked with `ReferralCode.normalize` and against the user's own code before sending; the refusals show their messages; then the board is read again), and the friends leaderboard (rank, name or "You", forecast score, resolved forecasts, each row read out as one sentence), or "Invite friends to compare forecasts." when alone. `ReferralCode` gained `minLength` and `maxLength`. 24 tests; the new files at 100% line coverage. The route goes live in G9, with Portfolio's link.
- [x] **G6.** AI brief: `lib/modules/ai_brief/` (view model, view, binding; the binding drops a route ticker that is not a market ticker). The market title (through `MarketTitles`), when it was written, "Why the odds moved", key dates (the new `Formatters.day`, which never moves a calendar day by time zone), sources (title and host, never opened) and the disclaimer, all as plain server text. 404 shows "There's no brief for this market yet."; 403 `pro_required` replaces the page with the paywall (`PaywallSource.briefTeaser`); other failures retry. `AiBriefViewed` is tracked once per screen. 19 tests; the new files at 100% line coverage. The route (behind `ProMiddleware`) goes live in G9.
- [x] **G7.** Alerts and push, without `firebase_messaging` (it waits for the owner's OK). `PushService` with `UnavailablePushService` (never allowed, so nothing is pushed; `alertTicker` accepts only `{type: alert, ticker}` with a market ticker), `DeviceRegistration` (the token to `POST /devices` after sign-in, at launch with a session and on a new token, only with permission) and `PushOpener` (a tapped alert opens its market; one arriving in the app shows a message with View; only for a signed-in, onboarded user), registered in `InitialBinding` (`AppServices.push`); `DialogService.showMessageWithAction`. `lib/modules/alerts/` (each alert's market title and what it watches, Delete, a tap opens the market; "No alerts yet" with Browse markets; while notifications are off, a note with Turn on) and `lib/modules/market_alerts/` (`Routes.marketAlerts`, `/markets/:ticker/alerts`: switches for big price moves, result and closing soon that save at once and spring back on a failure; custom alerts at a whole-number price from 1 to 99 for Pro, with Delete; without Pro a note opens the paywall, `PaywallSource.customAlert`, and Pro is read again on return; the first alert saved asks for notifications once, and a refusal keeps the alert and shows the note). The bell on Market detail opens it. `AlertCreated` and `AlertDeleted` are tracked. 66 new tests; the new files at 100% line coverage. Both routes go live in G9.
- [x] **G8.** Pro paywall, without `purchases_flutter` (it waits for the owner's OK). `PurchasesService` (`identify` with the opaque account id, `packages`, `buy`, `restore`; `ProPackage` carries the store's price text) with `UnavailablePurchasesService`; the dev `MockPurchasesService` (the mock `/config` products priced `[TODO: price]`) and `MockAccountState`, applied by `MockRoutes.build(account:)` to the `/me` answers, so a mock purchase turns Pro on; `AppServices.purchases`, registered in `InitialBinding`; `AccountRepository.me(refresh: true)`. `lib/modules/pro/` (`ProViewModel`, view, binding reading the `PaywallSource` argument): what Pro adds, the plans of the `/config` products with the store's price, Subscribe, Restore purchases and the terms from `/config`; no store, product or terms says "Pro isn't available yet."; with Pro, "Pro is on" and nothing to buy. After a purchase or a restore, `/me` is read up to three times two seconds apart: Pro on applies `isPro` to the session, says "You have Pro." and goes back; still off says the purchase is being confirmed; a cancelled purchase changes nothing. `PaywallViewed` (with a source) and `ProPurchased` are tracked. Market detail's Pro link passes `PaywallSource.briefTeaser`. 42 new tests; the new files at 100% line coverage. The route goes live in G9.
- [x] **G9.** Wiring. The seven Sprint 5 routes (`aiBrief`, `marketAlerts`, `alerts`, `pro`, `referral`, `profile`, `limits`) open their real screens in `app_pages.dart` with their guards; the placeholder helper is gone (`_sprints` in `app_pages_test.dart` is empty, ready for a later sprint's routes). `TestInitialBinding` registers `PushService`, `PurchasesService`, `SessionReminderService`, `DeviceRegistration` and `PushOpener` like `InitialBinding`. Portfolio links to Invite friends under Activity. README: the status reads Sprint 5, and an Engagement section. `test/flows/engagement_flow_test.dart` walks the spec's four flows (section 7) over the dev mock API: Profile → Get Pro → subscribe (the dev mock store) → Market detail → AI brief; Market detail → bell → a result alert (asking once for notifications) → Alerts → delete; Portfolio → Invite friends → copy → leaderboard; Limits → every 30 minutes → the reminder after 30 minutes (the real `TimedSessionReminderService` on a test clock). Two more walks: the brief card's paywall with the real `GetDialogService` ("You have Pro." shows over Market detail), and a Pro user (`MockAccountState.isPro`) reading the brief. In a widget test a Dio request needs the test clock to move (it starts with a zero-length timer): start such work unawaited and pump, since awaiting it alone never completes. `mockApiClient(routes:)` takes `MockRoutes.build(account: ...)`. Two fixes the walks found: `GetNavigationService.back()` pops the navigator itself, because `Get.back()` closes an open message instead and left the paywall open after "You have Pro." (also the Done buttons of Position, Order result and Payout while a message showed); and Market detail (`pro`, an `RxBool`) and Profile read Pro again when the paywall closes, so a purchase shows at once.
- [x] **G10.** Full check, coverage, security review, then the PR "Sprint 5: engagement" with base `sprint-4-trading`. Update this file. Done: [PR #6](https://github.com/technamah-dev/foresight-app/pull/6). Full check: All checks passed (1,884 tests). Coverage: 99.76% of `lib/` lines; in the files Sprint 5 added or changed only const constructors are not run, plus GetX's no-navigator fallback in `navigation_service.dart` (Sprint 3). Security review by hand, without the skill's subagents: no findings (push data opens a market only with a valid ticker, for a signed-in, onboarded user; device tokens are never logged and the redactor masks them; brief, reward and leaderboard text is plain, and sources are never opened; names, codes, alert prices and tokens are checked before sending; Profile is screen protected, and the email and phone never reach logs or analytics; the server decides Pro through `/me`; the mock store and mock Pro state are dev only; no keys or secrets). The owner was asked about `firebase_messaging` and `purchases_flutter` with the PR.
- [x] **G11.** Add `firebase_messaging` 17.1.0 and `purchases_flutter` 12.2.0 (the owner's OK, 2026-12-13). `FirebasePushService` behind a `MessagingGateway`: permission is allowed or provisional; the launching alert, then taps, then foreground messages go through `alertTicker`; a failure means no permission, no token or an empty stream, logged by type only. Used in staging and prod once Firebase is up; dev keeps `UnavailablePushService`. `RevenueCatPurchasesService` behind a `RevenueCatGateway`: configured once with the opaque account id, `logIn` for a new account; the current offering's monthly and annual packages with the store's price text; it buys only a package from the last offering and only while signed in as the current account; backing out is `cancelled`; logs give error codes, never ids or messages. Used in an Android build given `--dart-define=REVENUECAT_ANDROID_KEY=...` (`Env.revenueCatAndroidKey`, empty in dev). README, spec §1 and §3 updated; the plugins' platform one-liners are left to the manual device check, as with App Check.

### H. Sprint 6 tasks (Phase 2 shells; spec `docs/sprints/SPRINT6_SPEC.md`)
- [x] **H0.** Branch `sprint-6-phase2-shells` and the spec. The owner asked on 2026-12-13 for the shells before Kalshi's TSV details; the questions are S6-1 to S6-5, drafted as an email to institutional@kalshi.com (since replaced by the reply in `docs/Foresight_Project_Context.md` §9.5).
- [x] **H1.** Seams: `RealMoneyOrder` (`real_money.dart`), `RealMoneyRepository` and its stub `KalshiTsvRealMoneyRepository` (every call `Err(UnknownFailure())`, nothing sent), and `RealMoneyGate` (`isOpen`: the flag and the server's eligibility; `canAct`: also a device that is not compromised). Tests. Done: `RealMoneyOrder.isValid` takes a market ticker and 1 to 9,999 contracts (an input bound, not a trading limit); the gate stays closed in a build `RealMoneyGuard` locks, whatever the server says.
- [x] **H2.** The five Phase 2 routes with their guards (the flag first, then auth, onboarding and eligibility; verify, deposit, withdraw and the order screen protected), closing the `TODO(sprint-6)` notes; the eligibility gate at `/real-money` (reads the region check again; the steps, Limits and support; the region and compromised-device states). The stand-ins in `app_pages_navigation_test` become the real routes. Tests. Done: verify, deposit, withdraw and the order are `SprintPlaceholderView`s until H3 and H4; `RealMoneyGate` is registered app-wide; the hub applies the region check's answer to the session, as onboarding does, so the guards see it; both redirect walks also run with the flag on, for all 16 session states.
- [x] **H3.** Verify identity, Add funds and Withdraw shells (`real_money/kyc/`, `deposit/`, `withdraw/`): `[TODO: ...]` copy and one action each through the stub; a compromised device blocks it. Tests. Done: the three share `RealMoneyStepViewModel` (it asks the gate before sending and never sends twice) and `RealMoneyStepBody`; the stub's failure carries "Real-money trading isn't available yet."; Add funds links to Limits for the deposit limit (H5 adds that section); `test/helpers/real_money_gate.dart` builds an open or closed gate for tests.
- [x] **H4.** The real-money order shell (`real_money/order/`): the market's title, Yes or No, contracts and a `[TODO: ...]` summary; Place order asks for the biometric step-up, then goes to the stub. Tests. Done: the gate is asked before the step-up, and the step-up before anything is sent; a device with no passcode or biometrics cannot place an order (build prompt §9; account deletion still lets one through, so a user can always delete their account); one idempotency key per intent; contracts run from 1 to 9,999 (an input bound, not a trading limit: S6-3). Every route now has its real screen, so `SprintPlaceholderView`, its test and its copy are gone.
- [x] **H5.** Limits: a "Real-money limits" section (deposit limit, maximum per trade, a break, self-exclusion, support resources), shown only when the gate is open. Tests. Done: every value is a `[TODO: ...]` (S6-3, S6-4) and nothing can be changed yet; raising a limit will need the step-up when it is real.
- [x] **H6.** Entry points: Profile's "Real-money account" and Market detail's "Trade with real money", shown only when the gate is open. Tests. Done: Profile's link opens the hub; Market detail's button sits under Buy Yes and Buy No, is disabled with them while the market is closed, and opens the real-money order on Yes.
- [x] **H7.** `test/flows/real_money_flow_test.dart` (the walks in spec §7) and a README section. Done: the flow turns real money on through mock-route transforms (the flag in `/config`, a region check that allows real money), not new fixtures, so the dev mock keeps real money off; `bootToHome` takes `realMoneyAllowed`, since such a region check skips the region check screen. README: a "Phase 2 shells" section and the status line.
- [x] **H8.** Full check, coverage, security review, then the PR "Sprint 6: Phase 2 shells" with base `sprint-5-engagement`. Update this file. Done: the full check passed (2,002 tests, the dev APK, the iOS simulator build, osv-scanner clean); the new Phase 2 code is fully (100% of lines) covered; a security review of the Sprint 6 diff found nothing to fix (no secrets, network calls or logging added; only the Phase 2 bindings build the stub; the five routes are guarded and the four money screens screen protected; the order's ticker passes the allow-list; Place order needs the step-up). The client-side gate is not a security boundary: the real integration needs the backend to enforce the flag, eligibility and limits too (TODO(backend), S6-3). PR #7.

### I. Sprint 7 tasks (hardening and store prep; spec `docs/sprints/SPRINT7_SPEC.md`)

- [x] **I0.** Branch `sprint-7-hardening` from `sprint-6-phase2-shells`, the spec and this list.
- [x] **I1.** Release builds: R8 and resource shrinking in release, `tool/build_release.sh` with `--obfuscate --split-debug-info=build/symbols`, symbols kept out of git. No signing (S7-2). Done: `tool/build_release.sh staging` built an obfuscated app bundle with symbols for arm, arm64 and x64 in `build/symbols/staging` (ignored by git); release builds stay on the debug key until the owner's upload key (S7-2); the README says how.
- [x] **I2.** Completed 2026-12-15. [Section 9 security review](docs/security/MASVS_REVIEW.md) records evidence and remaining release dependencies for each control. Added the minimum-version screen, device warning and Pro block, and a second Phase 2 gate check after authentication. Hardened app lock, deletion, cross-session retries and responses, store and push cleanup, sensitive fields, logging and BFF origin checks. Release HTTP and WebSocket calls require App Check tokens. The local gate passed with 2,025 tests, both dev builds and a clean OSV scan of 91 packages. Cloud Run pinning still waits for S7-3. Runtime detection remains unconfigured, staging monitors App Check and the backend still needs auth, config, device cleanup, deletion step-up and security reporting. See the review before release.
- [x] **I3.** Completed 2026-12-15. The [accessibility review](docs/accessibility/ACCESSIBILITY_REVIEW.md) covers all 30 module views, the required update and the device warning. Added shared Android and iOS tap target, label and text contrast checks, plus keyboard tests for Welcome and Sort. Kept 200% layout tests, exposed the date picker as a button and removed both contrast exceptions with owner approval. All 2,027 tests passed. TalkBack and VoiceOver checks remain for device testing.
- [x] **I4.** Completed 2026-12-15. [SectionList](lib/app/widgets/section_list.dart) builds rows on demand in Activity, Portfolio, Alerts, Market alerts, Invite friends, Market detail and the AI brief. Markets already uses a builder. The probability plot has its own repaint boundary and price ticks leave the chart widget intact. [ForegroundTimer](lib/core/utils/foreground_timer.dart) pauses fallback and practice polling and dev price ticks until resume, then starts a fresh interval. Pro confirmation waits for resume and the WebSocket checks the initial lifecycle state. All 2,040 tests passed, including a 1,000-row list and lifecycle regressions. No physical device profiling was performed.
- [x] **I5.** Completed 2026-12-15. Added the [Runner privacy manifest](ios/Runner/PrivacyInfo.xcprivacy), the [Play Data safety draft](docs/store/DATA_SAFETY.md) and privacy policy links on Sign-up and Profile. Both use `PRIVACY_POLICY_URL` at build time. Until S7-4 supplies an approved URL, the `[TODO: URL]` fallback shows an unavailable message. All 2,045 tests passed, both dev builds succeeded, the bundled manifest matched the source and OSV found no issues in 91 packages. The signed builds, provider disclosures and real deletion paths still need verification before submission. See question 18.
- [x] **Owner-requested UI redesign, 2026-12-16.** The [design gallery and research](docs/design/README.md) show 16 Flutter screens with sample data. Updated the shared light theme, navigation, accessibility states and screen layouts, including onboarding, discovery, practice trading, portfolio, alerts, settings and the guarded Phase 2 shells. Added an original app mark, Android and iOS launcher artwork, and the five approved [Inter weights and license](assets/fonts/README.md). No changes to the backend, feature gates, quotes, order calculations, authentication or privacy protections.
  - Verified all 78 Material icon references against the bundled font, five Android launcher sizes and 15 opaque iOS icons. Rendered the two sample flows at 400 × 900 and 320 × 640. Updated eight visual regression images and added tests for gradient and field contrast, market-card semantics at 200% and missing prices.
  - The final Flutter run passed 2,050 tests with no missed-tap warnings. Formatting, analysis, Android dev APK, iOS simulator build, privacy manifest and dependency scan passed. The full local check finished with “All checks passed.”
  - [Live accessibility checks](docs/accessibility/ACCESSIBILITY_REVIEW.md#device-checks-still-needed) remain open.
- [x] **I6.** Completed 2026-12-16. The [Google Play and App Store drafts](docs/store/LISTING.md) include practice-only copy, Android-only conditional Pro wording, a proposed Education category, adult rating notes and a six-screen capture plan. Verified field limits and local links. S7-4 approvals, production verification and final store assets remain open. Nothing was submitted.
- [x] **I7.** Completed 2026-12-16. Reviewed the Sprint 7 changes against the [spec](docs/sprints/SPRINT7_SPEC.md) and opened [draft PR #8](https://github.com/technamah-dev/foresight-app/pull/8) from `sprint-7-hardening` into `sprint-6-phase2-shells`. The branch diff passed whitespace checks. The full local run passed analysis, 2,050 tests, both dev builds and the privacy manifest comparison. OSV found no issues across 91 packages. The final line of `tool/check.sh` was `All checks passed.`
  - No additional merge blocker surfaced. The [security review](docs/security/MASVS_REVIEW.md), backend gaps, debug signing, device checks and S7-1 through S7-4 remain release dependencies. No merge, deployment or store submission.

### J. Sprint 8 tasks (authentication and accounts)

- [x] **J0.** Completed 2026-12-16. Wrote the [Sprint 8 specification](docs/sprints/SPRINT8_SPEC.md) and matched 11 Flutter operations to backend stubs at `13295cd`. No backend or dependency changes.
- [x] **J1.** Shared request and response examples for the 11 operations plus a deletion-code request. Flutter handles legacy and new App Check failures without refreshing credentials.
- [x] **J2.** Local SQLite migration, unique verified contacts, atomic writes and restart tests in backend commit `f18618e`. Two connections share the same temporary schema.
- [x] **J3.** Synthetic email and phone challenges with keyed verifiers, contact and source limits, expiry, attempt budgets and provider failure tests.
- [x] **J4.** 15-minute access, rotating refresh with a provisional 30-day family lifetime, replay revocation and single or all-device logout. Delayed onboarding responses cannot authorize a replacement session.
- [x] **J5.** Server-injected test region and versioned policy, unknown and blocked regions, minimum version and birthday boundaries. Real money remains off.
- [x] **J6.** Account ownership, display name, notification preference, date of birth and timestamped consent history. Stale disclosures require renewed consent.
- [x] **J7.** Fresh deletion-only code tied to the session, cancellation, failed delivery, resend and rollback tests. Local records and sessions removed on success. External cleanup and legal retention remain open. Updated the security and privacy worksheets.
- [x] **J8.** Both channels passed `flutter test tool/accounts_loopback_test.dart` using the sibling backend. Tested cold start, restoration, invalid code, blocked region, policy revision, profile edits and deletion across devices. Widget tests cover navigation separately.
- [x] **J9.** Local review on 2026-12-16. Both full checks ended with `All checks passed.` Flutter passed 2,056 tests plus two separate loopback tests, Android debug and iOS simulator builds, privacy manifest checks and OSV. Backend passed 89 tests with 94.91% line coverage. [App review](https://github.com/technamah-dev/foresight-app/pull/9) targets Sprint 7 and [backend PR #1](https://github.com/technamah-dev/foresight-backend/pull/1) targets main. Normal account routes remain closed. See Sprint 8 §5 for external integration decisions.

### K. Sprint 9 tasks (local practice trading)

- [x] **K0.** [Scope and assumptions](docs/sprints/SPRINT9_SPEC.md) for the five Sprint 4 operations. No new dependencies or services.
- [x] **K1.** Backend `2738034` adds SQLite schema 2 with a journal, holdings, receipts and terminal outcomes. One 10,000-point grant on first successful use. Session, region, age and current consent checked on every request. Practice points have no cash value.
- [x] **K2.** Whole-contract buys at the implied ask and full sales at the bid. Owner-scoped UUID keys return the saved result on retries. Local fixtures have zero fee.
- [x] **K3.** Portfolio and position responses, signed activity, owner-scoped cursors and account deletion cleanup. Reopening replaces the closed summary and preserves journal history.
- [x] **K4.** Internal binary settlement pays correct contracts once, excludes early exits and scores each settled holding. No public resolution route or live feed.
- [x] **K5.** Eleven practice backend tests plus email and phone Flutter flows over loopback. Verified migration, concurrent requests, rollback and retries. Run `flutter test tool/accounts_loopback_test.dart` with both sibling Sprint 9 branches. No external market calls.
- [x] **K6.** Both full gates ended with `All checks passed.` Backend passed 100 tests with 95.91% line coverage. Flutter passed 2,056 tests plus two loopback flows, Android debug and iOS simulator builds, bundled privacy manifest and OSV checks. [App review](https://github.com/technamah-dev/foresight-app/pull/10) and [backend review](https://github.com/technamah-dev/foresight-backend/pull/2) target the Sprint 8 branches. No deployment.

### L. Sprint 10 tasks (local engagement backend)

- [x] **L0.** [Scope and verification](docs/sprints/SPRINT10_SPEC.md). Local account injection only. Backend `c57b1fd` upgrades temporary SQLite to schema 3. No new packages, Firebase changes or live traffic.
- [x] **L1.** Private saved markets with idempotent add and remove. Flutter data source validates ticker paths and rejects malformed lists. Saving does not subscribe to alerts.
- [x] **L2.** Standard move, result and closing rules, plus two Pro-only thresholds. Local server controls access, duplicate detection and quota. Pro status is synthetic.
- [x] **L3.** Device binding by keyed digest, ordered synthetic events and local inbox. Tested repeated events, interrupted writes, consent changes, token replacement, sign-out and deletion. No live push.
- [x] **L4.** Stable invitation codes and single redemption. No automatic invites or rewards. Deletion removes the relationship and preserves the guest's redeemed status.
- [x] **L5.** Direct friends only. Reuses portfolio scoring, shares ranks for ties and lists unscored users last. No contact fields in leaderboard responses.
- [x] **L6.** Both full gates ended with `All checks passed.` Flutter passed 2,059 tests plus two loopback journeys, Android debug and iOS simulator builds, privacy manifest and OSV checks. Backend passed 111 tests with 96.38% line coverage. Both draft reviews target Sprint 9.

### M. Sprint 11 tasks (saved markets, notifications and Pro)

- [x] **M0.** [Scope and verification](docs/sprints/SPRINT11_SPEC.md). Kept existing guarded routes, package versions and test-only account injection.
- [x] **M1.** Save and remove from market detail, open saved markets from Home and remove from the list. Dev examples reset on session change. No automatic subscription.
- [x] **M2.** Newest-first in-app notifications with read state, market links and access to alert settings. Local history keeps up to 100 per account independently of push permission.
- [x] **M3.** Backend `f40de43` upgrades temporary SQLite to schema 4. Synthetic purchase, renewal, cancellation, restore and revocation control the profile, custom alerts and brief access. Covered duplicate and late events, restart and account deletion.
- [x] **M4.** Serve current sample content to Pro members only. Check source links, dates and freshness. Production products, terms, source rights and generation remain open.
- [x] **M5.** Both full gates ended with `All checks passed.` Flutter passed 2,068 tests, two additional Flutter to Fastify journeys, Android debug and iOS simulator builds, privacy manifest and OSV checks. Backend passed 115 tests with 96.52% line coverage. Both draft reviews target Sprint 10.

### N. Sprint 12 tasks (notification controls)

- [x] **N0.** [Scope and checks](docs/sprints/SPRINT12_SPEC.md). Selected notification opt-out from open item 21. No new packages or external services.
- [x] **N1.** Backend `bb360c1` migrates temporary SQLite to schema 5. Pausing clears queued pushes for all devices on the account. Notices and alert rules survive. Resuming allows future events only.
- [x] **N2.** Bulk read accepts up to 100 IDs from the loaded list. The server ignores other accounts' IDs and leaves later arrivals unread.
- [x] **N3.** Added push pause, unread filter and Mark all as read to the inbox. Empty states keep the pause switch available. Failed writes preserve the last confirmed state.
- [x] **N4.** Exercised restart, deletion, replacement devices, account isolation, late arrivals, malformed batches, failed writes, duplicate taps, normal and double text sizes, and two Flutter to Fastify journeys.
- [x] **N5.** Both full gates ended with `All checks passed.` Flutter passed 2,070 tests, Android debug and iOS simulator builds, privacy manifest and OSV checks. Android warned about future Kotlin Gradle plugin compatibility in `freerasp`. Recheck before upgrading Flutter. Backend passed 118 tests with 96.61% line coverage. Both draft reviews target Sprint 11.

### O. Sprint 13 tasks (leaderboard privacy)

- [x] **O0.** [Scope and checks](docs/sprints/SPRINT13_SPEC.md). Selected friend visibility from item 21. Mutual sharing is a local assumption for review. No new packages or external calls.
- [x] **O1.** Backend `6ded222` migrates temporary SQLite to schema 6. New and migrated users start private. Sharing persists across restart and is removed on account deletion.
- [x] **O2.** Eligible direct friends must both opt in. Hidden friends do not affect ranks. Referral history and redemption constraints survive withdrawal.
- [x] **O3.** Added a switch, audience explanation and refresh on Invite friends. Unconfirmed changes trigger a fresh read. Dev examples reset with the session.
- [x] **O4.** Verified migration, restart, eligibility, withdrawal, account deletion, ranking, accessibility, failed requests and both Flutter to Fastify journeys.
- [x] **O5.** Both full gates ended with `All checks passed.` Flutter passed 2,074 tests, Android debug and iOS simulator builds, privacy manifest and OSV checks. The existing `freerasp` Kotlin migration warning remains. Backend passed 121 tests with 96.64% line coverage. Both draft reviews target Sprint 12.

### P. Sprint 14 tasks (invite controls)

- [x] **P0.** [Scope and checks](docs/sprints/SPRINT14_SPEC.md). Continued referral abuse controls from item 21 with no new packages or live services.
- [x] **P1.** Backend `d8d8b84` migrates temporary SQLite to schema 7. Conditional replacement retires the old code in one transaction. Stale retries return the latest summary. Sharing, friends and redemption history survive.
- [x] **P2.** Local limits allow three replacements and five redemption attempts per account in separate one-minute windows. Deletion clears counters and keyed digests. Production values, retention and monitoring remain open.
- [x] **P3.** Confirm before replacing, prevent conflicting actions and read back the latest summary on failure. Dev examples reset on session change.
- [x] **P4.** Verified stale requests, rollback, account isolation, migration, restart, expiry, deletion, cancellation, repeated taps, accessibility, double text size and both Flutter to Fastify journeys.
- [x] **P5.** Both full gates ended with `All checks passed.` Flutter passed 2,078 tests, Android debug and iOS simulator builds, privacy manifest and OSV checks. The existing `freerasp` Kotlin migration warning remains. Backend passed 124 tests with 96.51% line coverage. Both draft reviews target Sprint 13.

### Q. Sprint 15 tasks (session controls)

- [x] **Q0.** [Scope and checks](docs/sprints/SPRINT15_SPEC.md). Extended the J4 sign-out controls without new packages, schema changes or live sessions.
- [x] **Q1.** Backend `e3fc471` counts unexpired refresh sessions other than the caller. The response contains only a count. Multiple sessions can belong to one device.
- [x] **Q2.** Confirmed revocation removes other sessions, refresh tokens, pending deletion challenges, registrations and queued pushes in one transaction. The current login, unrelated accounts and notification history survive.
- [x] **Q3.** Profile requests a fresh count on tap. Users can cancel, confirm or retry. Dev examples start at two other sessions and reset on account change.
- [x] **Q4.** Verified expiry, rollback, restart, isolation, cancellation, failed requests, session changes, accessibility, double text size and both Flutter to Fastify journeys.
- [x] **Q5.** Both full gates ended with `All checks passed.` Flutter passed 2,086 tests, Android debug and iOS simulator builds, privacy manifest and OSV checks. The existing `freerasp` Kotlin migration warning remains. Backend passed 127 tests with 96.54% line coverage. Both draft reviews target Sprint 14.

### R. Sprint 16 tasks (alert retries)

- [x] **R0.** [Scope and checks](docs/sprints/SPRINT16_SPEC.md). Continued open item 21 using synthetic outcomes only.
- [x] **R1.** Schema 8 preserves pending messages across upgrade. Temporary failures retry after one and two seconds. Permanent failures discard the message and invalid devices lose their registration and queued messages.
- [x] **R2.** Tested permission and entitlement changes, expired sessions, token replacement, account deletion, logout and push pause. In-app history remains independent of push retries.
- [x] **R3.** Flutter sends registration writes one at a time and rechecks the latest token. Tested disposal, permission loss and account changes during pending writes.
- [x] **R4.** Both email and phone loopback journeys verified that a delayed push keeps the same single unread notice. Backend passed 137 tests with 96.6% line coverage.
- [x] **R5.** Both full gates ended with `All checks passed.` Flutter passed 2,090 tests, Android debug and iOS simulator builds, privacy manifest and OSV checks. The existing `freerasp` Kotlin migration warning remains. Both draft reviews target Sprint 15.

### S. Sprint 17 tasks (watchlist search and sorting)

- [x] **S0.** [Scope and checks](docs/sprints/SPRINT17_SPEC.md). Selected watchlist navigation as an app-only improvement.
- [x] **S1.** Added case-insensitive title and ticker search, whitespace trimming, three sort orders and a ticker tie-breaker. Sorting leaves the original save sequence intact.
- [x] **S2.** Added a clear button and a no-match state with a reset action. Kept the empty watchlist, loading and error screens.
- [x] **S3.** Tested search, sort, refresh, return from market detail, removal, asynchronous titles and the existing inbox flows. Inspected rendered watchlist and no-match screens.
- [x] **S4.** All 33 focused tests and 2,091 full-suite tests passed. Android debug and iOS simulator builds, privacy manifest and dependency checks passed. The existing `freerasp` Kotlin warning remains. The full gate ended with `All checks passed.`

### T. Sprint 18 tasks (offline banner and kept data)

- [x] **T0.** [Scope and checks](docs/sprints/SPRINT18_SPEC.md). Build prompt §8 asks for an offline banner and cached data. `ConnectionMonitor` judges reachability from API outcomes only, with no new package.
- [x] **T1.** Added the banner above every route, under the app lock and privacy cover. It takes over the status bar inset, never resets the route below, announces itself to screen readers and checks `GET /config` every 15 seconds in the foreground.
- [x] **T2.** Activity, the watchlist, the inbox, the alert rules, Invite friends and Market alerts keep loaded data on a failed refresh and show an out-of-date notice with Try again. A failed first load still shows the error view.
- [x] **T3.** Added pull to refresh to Activity, the alert rules, Invite friends and Market alerts. Refreshing Activity restarts paging from the first page.
- [x] **T4.** Nothing is saved between launches. Saving Kalshi market data on the device waits for the owner (open question 23).
- [x] **T5.** 2,129 tests passed, including the monitor, the banner at normal and double text size, each screen's refresh paths and the app shell under the app lock. Android debug and iOS simulator builds, privacy manifest and dependency checks passed. The existing `freerasp` Kotlin warning remains. The full gate ended with `All checks passed.`

### U. Sprint 19 tasks (pause updates on covered screens)

- [x] **U0.** [Scope and checks](docs/sprints/SPRINT19_SPEC.md). Build prompt §8 says realtime should subscribe only while a screen is visible. Only a pushed page counts as covering; dialogs and sheets don't.
- [x] **U1.** `ForegroundTimer` can pause. On resume it restarts the interval and ticks at once only if a full interval passed while paused.
- [x] **U2.** `LivePrices` drops its subscriptions and polling while paused, then subscribes again and refreshes once on resume.
- [x] **U3.** Home and Market detail pause live prices. Portfolio, Position and the Trade sheet pause their timers. A screen covered before its first load starts paused.
- [x] **U4.** 2,150 tests passed, including the timer, live prices, the listener with pages, dialogs, sheets and back navigation, each screen's pause and resume, and the markets journey, which checks that the socket unsubscribes under the Trade sheet. Android debug and iOS simulator builds, privacy manifest and dependency checks passed. The existing `freerasp` Kotlin warning remains. The full gate ended with `All checks passed.`

### V. Sprint 20 tasks (quality gates)

- [x] **V0.** [Scope and checks](docs/sprints/SPRINT20_SPEC.md). Build prompt §11 sets at least 80% for view models and repositories. The floor applies to files ending `_view_model.dart` and files under `lib/data/repositories/`.
- [x] **V1.** `tool/coverage_floor.dart` fails when a group or a file in it is below 80%, or when the report has no files for a group. `tool/check.sh` runs it after the tests in both modes and now also checks the formatting of `tool/`.
- [x] **V2.** Tested the referral repository's code replacement and sharing calls, including a code that didn't change and sharing the server didn't confirm.
- [x] **V3.** Markets search turns off autocorrect, suggestions and personalised learning.
- [x] **V4.** 2,160 tests passed, including seven for the floor script with sample reports. The floor step reported view models at 99.4% and repositories at 100%. Android debug and iOS simulator builds, privacy manifest and dependency checks passed. The existing `freerasp` Kotlin warning remains. The full gate ended with `All checks passed.`

### W. Sprint 21 tasks (realistic mock data)

- [x] **W0.** [Scope](docs/sprints/SPRINT21_SPEC.md): the dev flavour's mock layer only, in the JSON shapes of the Sprint 4 and 5 specs, so the fixture contract tests still hold.
- [x] **W1.** One live price per market, shared by the mock live prices and the mock API's list, detail, order book and price history.
- [x] **W2.** Practice orders, positions, closing and activity that change with what the user does, with the Sprint 4 refusals and idempotency keys.
- [x] **W3.** Alerts and the session reminder read back what was saved. Signing out resets the practice state.
- [x] **W4.** 2,191 tests passed, including 13 that drive the mock API through the app's real API client and data sources (order, portfolio, close, refusals, idempotency, alerts, reminder) and 22 on the edge cases and the shared live price. The floor step reported view models at 99.4% and repositories at 100%. Android debug and iOS simulator builds, privacy manifest and dependency checks passed. The existing `freerasp` Kotlin warning remains. The full gate ended with `All checks passed.` On the Galaxy S10e (over Wi‑Fi debugging, as USB had dropped): Bitcoin's chart, prices and chance agreed; 100 points of Yes at 21 filled 476 shares for 99.96, the balance and position followed the live price, selling early at 18 returned 85.68, and Activity listed both trades. No Flutter errors were logged.

### X. Sprint 22 tasks (dark theme)

- [x] **X0.** [Scope and tokens](docs/sprints/SPRINT22_SPEC.md): the palette the owner approved on 2026-12-17, one dark partner per light token.
- [x] **X1.** `AppTheme.dark` with a complete dark `ColorScheme` and `SemanticColors.dark`; the app follows the phone's dark-mode setting.
- [x] **X2.** Brand panels and the mark keep their light colours; text on Yes, No, Pro and warning fills follows the theme.
- [x] **X3.** 2,199 tests passed, including the dark palette's contrast pairs, the app following the phone into dark mode and back, and the brand panels staying light; then all 722 screen tests passed again in the dark theme, with their contrast, tap target and label checks. The floor step reported view models at 99.4% and repositories at 100%. Android debug and iOS simulator builds, privacy manifest and dependency checks passed. The existing `freerasp` Kotlin warning remains. The full gate ended with `All checks passed.` **Phone (Galaxy S10e, dark mode, dev build, 2026-12-17):** the lock screen, Welcome, sign in, region check, age and risk (with the date picker), Home and market detail looked right. The brand panels kept their colours, and the Buy Yes/No buttons showed dark text on the light fills. The trade sheet opened, and its text read correctly through the accessibility tree, but no screenshot could be taken. Portfolio and Profile were not reached, because the phone's Wi‑Fi debugging link kept dropping; the owner asked to record what was checked. Those screens are checked in dark by tests only.

### Y. Sprint 23 tasks (Kalshi data licence, F1 and F2)

- [x] **Y0.** [Spec](docs/sprints/SPRINT23_SPEC.md): what the licence the owner applied for on 2026-12-18 requires of the app and backend now.
- [x] **Y1.** App: "Powered by Kalshi Research" on every screen with Kalshi data; the market chart labelled "Price history".
- [x] **Y2.** Backend: production refuses to start without enforced App Check; a lower per-client limit on the market list.
- [x] **Y3.** App `tool/check.sh` ended with `All checks passed.`: 2,200 tests, then all 723 screen tests again in the dark theme; view models 99.4%, repositories 100%; Android debug and iOS simulator builds, privacy manifest and dependency checks. Backend `tool/check.sh` passed: 140 tests, 96.6% line coverage. Backend `main` a1d09c1 deployed to Cloud Run staging on 2026-12-18: health reports `kalshi-demo`; market detail, order book and candles answer 200; the market list answered 200 thirty times in a minute, then 429 `rate_limited`, while opening a market still answered 200. **Phone (Galaxy S10e, dark mode, dev build, 2026-12-18):** "Powered by Kalshi Research" showed on Home, Markets (above the first market), market detail (with "Price history" above the chart), the trade sheet, the order result, Position, Portfolio, Saved (with a market saved; the empty list shows no data and no credit), Inbox and the AI brief (Pro turned on in the mock store). The phone found two bugs, fixed in `sprint-23-credit-fix`: the dev mock config sent a placeholder attribution that replaced the credit on Home, Markets and market detail; and screen readers read the credit (and on Home, the Pro banner) as part of a neighbouring button or field. The credit and the featured panel are now their own semantics nodes, confirmed on the phone's accessibility tree. That fix passed the full `tool/check.sh` (2,201 tests, 724 dark screen tests).

### Z. Sprint 24 tasks (theme setting)

- [x] **Z0.** [Spec](docs/sprints/SPRINT24_SPEC.md): Same as phone, Light or Dark, chosen in Profile.
- [x] **Z1.** `ThemeService` saved in secure storage, read before the first frame, kept on sign-out; the app applies it at once.
- [x] **Z2.** The Theme row in Profile and `DialogService.choose`.
- [x] **Z3.** `tool/check.sh` ended with `All checks passed.`: 2,217 tests, then all 730 screen tests again in the dark theme; view models 99.4%, repositories 100%; Android debug and iOS simulator builds, privacy manifest and dependency checks. On the S10e (phone in dark mode, dev build): Profile shows the Theme row and the three-choice dialog; Light turned the app light at once (Markets background 244,246,252); Dark turned it back with the row reading "Theme · Dark"; after a force-stop the app opened dark on the lock screen, so the choice is kept. Profile blocks screenshots, so its colours were read from other screens.
- [x] **Z4.** Merged on 2026-12-18: #27 then #28 (retargeted to `main`); app `main` c487b46.

### AA. Sprint 25 tasks (top of the book only)

- [x] **AA0.** [Spec](docs/sprints/SPRINT25_SPEC.md).
- [x] **AA1.** Backend: no Kalshi order book call; the route sends the best asks only.
- [x] **AA2.** App: `Orderbook` without levels; mocks and tests on the new shape.
- [x] **AA3.** Backend `tool/check.sh`: `All checks passed.`, 137 tests, 96.6% of lines. App `tool/check.sh`: `All checks passed.`, 2,214 tests, then all 730 screen tests again in the dark theme; view models 99.4%, repositories 99.5% (the one unrun line is the `const` constructor of the untouched Phase 2 stub `KalshiTsvTradingRepository`).
- [x] **AA4.** Merged #30, #31 and backend #11 on 2026-12-18 and deployed the backend to staging (version fb21ccf). Smoke test: `GET /v1/markets/KXWARMING-50/orderbook` answered 200 with exactly `{"ticker","impliedYesAsk":null,"impliedNoAsk":"0.4600"}` (Kalshi's Yes ask was 1.0000, so no one sells Yes); detail and candles 200; a bad ticker 400.
- [x] **AA5. App Check enforced on staging (2026-12-18, owner: "do it by yourself").** Enabled the Firebase App Check API in `foresight-tn-staging` and registered the S10e staging build's debug token through the App Check API; the token is in no file in git. Cloud Run logs showed the phone's requests flagged `app_check_failed: missing` before registration and none after. Backend #12 makes `tool/deploy-staging.sh` enforce by default; deployed 2190269. Checked: markets, detail and config without a token, or with a fake one, get 403 `integrity_check_failed`; health 200; the phone's staging build still gets through (its `/v1/config` calls reached the route, 501 as usual on staging).

### AB. Sprint 26 tasks (accounts on Firestore)

- [x] **AB0.** [Spec](docs/sprints/SPRINT26_SPEC.md).
- [x] **AB1.** Backend: the account storage interface, the SQLite store behind it, and `FirestoreAccountRepo`.
- [x] **AB2.** The account suite on both stores, including two servers sharing one store, concurrent sign-ins and refreshes, and nothing left after deletion; `tool/check.sh` runs it on the Firestore emulator.
- [x] **AB3.** Backend `tool/check.sh`: `All checks passed.`, 148 tests (the account suite on SQLite and the Firestore emulator), 96.9% of lines, `firestore-repo.ts` 100%. The app's loopback test passed against the branch. Merged on 2026-12-18 at the owner's request: backend #13 (`main` e31f140, same tree as the checked branch), then app #36.
- [x] **AB4.** Sprint 27: the practice ledger on Firestore ([spec](docs/sprints/SPRINT27_SPEC.md)). Merged on 2026-12-18 at the owner's request: backend #14 (`main` 65f1c6f, same tree as the checked branch), then app #37. Backend `tool/check.sh`: `All checks passed.`, 159 tests (practice and account suites on SQLite and the Firestore emulator), 97.1% of lines, `practice/firestore.ts` 100%; the app loopback test passed.
- [x] **AB5.** Sprint 28: watchlists, alerts, notifications, membership and friends on Firestore ([spec](docs/sprints/SPRINT28_SPEC.md)). Backend `tool/check.sh`: `All checks passed.`, 192 tests (engagement, practice and account suites on SQLite and the Firestore emulator), 97.6% of lines, `engagement/firestore.ts` 99.6%; npm audit 0, OSV no issues. The app loopback test passed against the branch. Merged on 2026-12-18 at the owner's request: backend #15 (`main` 32efd43, same tree as the checked branch), then app #38.
- [x] **AB6.** The owner decided on 2026-12-18 to keep the test-only SQLite store: it runs the schema upgrade and rollback tests and the app's loopback test. It is never deployed; Firestore is the production store.

### C. Next sprints (stacked; see build prompt §13)
The owner decided on 2026-12-12 not to wait for merges. Each sprint branches from the previous sprint's branch, and its PR targets that branch. The owner reviews and merges them in order.

- [x] **Sprint 2, onboarding:** Welcome, Sign up, OTP, Region check, Age and risk, consent storage, account deletion. In review as PR #3.
- [x] **Sprint 3, markets:** Home, Markets list, Market detail with chart, a realtime service with throttling. In review as PR #4.
- [x] **Sprint 4, practice trading:** trade sheet, order result, position, portfolio, activity, resolved payout, forecast score. In review as PR #5.
- [x] **Sprint 5, engagement:** alerts with push, AI brief (Pro), Pro paywall with RevenueCat, referral and leaderboard, limits, profile. In review as PR #6, with `firebase_messaging` and `purchases_flutter` (G11).
- [x] **Sprint 6, Phase 2 shells:** behind the flag only. In review as PR #7 (list H): the owner asked on 2026-12-13 for the shells before Kalshi's TSV details, which stay `[TODO: ...]`.
- [x] **Sprint 7, hardening and store prep.** In review as [draft PR #8](https://github.com/technamah-dev/foresight-app/pull/8) (list I).
- [x] **Sprint 8, authentication and accounts.** Local integration in review (list J). Production and staging changes remain on hold.
- [x] **Sprint 9, practice trading backend.** Local integration in review (list K).
- [x] **Sprint 10, engagement backend.** Local integration in review (list L).
- [x] **Sprint 11, saved markets, notifications and Pro.** Local integration in review (list M).
- [x] **Sprint 12, notification controls.** Local integration in review (list N).
- [x] **Sprint 13, leaderboard privacy.** Local integration in review (list O).
- [x] **Sprint 14, invite controls.** Local integration in review (list P).
- [x] **Sprint 15, session controls.** Local integration in review (list Q).
- [x] **Sprint 16, alert retries.** Local integration in review (list R).
- [x] **Sprint 17, watchlist search and sorting.** App only (list S).
- [x] **Sprint 18, offline banner and kept data.** App only (list T).
- [x] **Sprint 19, pause updates on covered screens.** App only (list U).
- [x] **Sprint 20, quality gates.** App only (list V).
- [x] **Sprint 21, realistic mock data.** App only, dev flavour (list W).
- [x] **Sprint 22, dark theme.** App only (list X).
- [x] **Sprint 23, what the Kalshi data licence requires.** App and backend (list Y).
- [x] **Sprint 24, theme setting.** App only (list Z).
- [x] **Sprint 25, top of the book only.** App and backend (list AA).

For each sprint:
1. Write `docs/sprints/SPRINTn_SPEC.md`, listing the files and packages first, as build prompt §14 requires.
2. Build it, then run `tool/check.sh`.
3. Review it, then open the PR.

---

## 6. Decisions already made by the owner
- **Apple team:** `MYR439P79J` is **not** TechNamah's and has been removed. iOS device and App Store builds need the real team ID later.
- **API hosts:** use the staging API hosts. Until the backend is deployed, the hosts are placeholders on `.invalid` and dev uses mock data.
- **Account deletion** needs sign-in only, not onboarding.
- **CI:** no GitHub Actions. Local `tool/check.sh` plus the pre-push hook. Dependabot (pub only) is allowed.
- **Commit identity:** TechNamah, with the noreply email above. The baseline commit on `main` was rewritten to this identity.
- **Backend hosting:** Cloud Run free tier, billing linked, with a budget alert.
- **iOS** is postponed.
- **Light and dark themes.** The owner approved the dark palette on 2026-12-17 (Sprint 22). The owner approved bundling Inter. The app includes weights 400 to 800 and the license.
- **Contrast (owner approved 2026-12-15).** "No" uses `#C1400C` on `#FFEBDD` and the UI refresh uses muted text `#55647C` on `#E9EEFA`. All tested text pairs must reach 4.5:1 without exceptions.
- **No error colour** token exists, so the theme uses the warning pair (`#9A3412` on `#FFF1E8`).

- **Stacked sprints (2026-12-12):** start the next sprint without waiting for the previous PR to merge (see section 5 C).
- **Backend deploy (2026-12-12):** approved and done; see section 4.
- **osv-scanner (2026-12-12):** installed with Homebrew, so both check scripts run the vulnerability scan.
- **Review pause (2026-12-17):** after Sprint 20, start no new sprint until the owner has reviewed the stack and says to continue. Work only on review comments meanwhile.
- **Sprint 21 (2026-12-17):** after the phone test the owner asked for realistic mock data, so practice trading can be tried on the dev build. The pause holds for anything after it.
- **Dark theme approved (2026-12-17):** the owner approved the proposed dark palette and asked for it to be built (Sprint 22). The app followed the phone's setting, with no in-app switch, until Sprint 24.
- **Kalshi data licence (2026-12-18):** the owner applied for Kalshi's data licence as TechNamah LLP: Display Data Usage, Basic Display Tier, Level 1 (top of the book only), live and historical data (reference `INST_1797563233314_k7t0ni9kl`). Identity verification was done the same day. Its terms are in the context doc §8; the work they require is section F of the [launch decisions](docs/OWNER_DECISIONS.md).
- **Licence work (2026-12-18):** the owner asked for F1 and F2 (Sprint 23: "Powered by Kalshi Research" on every screen with Kalshi data, the "Price history" label, prod refusing to start without App Check enforcement, a lower market-list rate limit), the [data-handling record](docs/partners/kalshi/data-handling-record.md) (F4) and the top-of-book fix (F6, Sprint 25).
- **Log retention (2026-12-18):** keep it free. Request logs stay on Cloud Logging's default 30 days; nothing pays for longer retention. The licence's 5-year records (§13) are the data-handling record, git history and the Cloud Run revision history, so keep the record current with every change to how Kalshi data is handled.
- **Firestore (2026-12-18):** the owner approved launch decision A3: accounts and the practice ledger move from test-only SQLite to Firestore, in three sprints (26 accounts, 27 practice, 28 engagement). Approved with it: the official `@google-cloud/firestore` package in the backend, and Java 21 plus the free Firestore emulator for the backend's tests.
- **SQLite store kept (2026-12-18):** after Sprint 28 the owner decided to keep the test-only SQLite store (AB6) rather than retire it. It runs the schema upgrade and rollback tests and the app's loopback test without Java or the emulator, and is never deployed.
- **Theme setting (2026-12-18):** the owner asked for a light and dark option in settings (Sprint 24). Profile → Theme offers Same as phone (the default), Light and Dark; the choice is kept on sign-out.

## 7. Open questions for the owner (ask; don't guess)
1. TechNamah's Apple team ID (when iOS resumes).
2. **Resolved 2026-12-16.** The owner approved the [Inter font files](assets/fonts/README.md).
3. Whether to add a dedicated error colour token.
4. **freeRASP.** It needs a watcher email and the SHA-256 of every signing key (including Play App Signing). Its free tier sends threat telemetry to Talsec. Accept it, or choose another approach?
5. **Compromised-device reports.** Build prompt §9 asks for them to go to the backend, but §7 has no endpoint for it. Define one?
6. **Backend error envelope.** Confirm `{"error":{"code","fields"}}` and the codes `region_not_allowed` and `integrity_check_failed`.
7. **App Check console steps.** **Staging done 2026-12-18** at the owner's request: the free App Check API is on in `foresight-tn-staging`, the S10e staging build's debug token is registered there ("S10e staging", App Check > Apps > Manage debug tokens), and staging enforces App Check (backend #12). Another device's staging debug or profile build needs its own token registered, or a deploy with `APP_CHECK_MODE=monitor` for a while. **Still open:** the release SHA-256 and Play Integrity for release builds, which wait on release signing (question 9). The dev flavour uses mock data and never calls the backend.
8. **iOS Keychain.** It survives an uninstall, so a reinstall can restore an old session. The proposed fix is a first-run marker, planned for Sprint 2.
9. **Release signing** (Android keystore and Play App Signing) and the final app name and bundle IDs. The current ones are placeholders.
10. **Kalshi.** Real API keys and the production move are needed later for the live socket and Phase 2, along with TSV integration details. The Sprint 6 questions are S6-1 to S6-5 in `docs/sprints/SPRINT6_SPEC.md`; Kalshi answered part of them on 2026-12-10, and the reply for the owner to send is in `docs/Foresight_Project_Context.md` §9.5 (drafted 2026-12-13). The data-only licence was applied for on 2026-12-18 (section 6); it waits on Kalshi's review, then a production key in Secret Manager. Kalshi's member agreement (1 Oct 2026; trading barred in 55 countries, India among them) and the Kal AI assistant terms (5 Dec 2026) are in `docs/partners/kalshi/`, with key terms in the context doc §8.
11. **Certificate pinning on Cloud Run.** Google replaces the `*.a.run.app` leaf key on its own schedule, so the planned leaf pins would break the app (the pins are in section 4). Proposal: in Sprint 7, pin the Google Trust Services certificate authorities as trust anchors. The alternative, a load balancer with our own key, costs money every month. Which one?
12. **Prod API host.** Every flavour uses the staging backend for now. When does prod get its own host?
13. **Sprint 2 (S2-1 to S2-4, in PR #3 and `docs/sprints/SPRINT2_SPEC.md` §7):** social sign-in clients; terms and privacy URLs; the two legal texts and their version; the minimum age per region. Also the analytics and crash-reporting providers.
14. **Sprint 3 (S3-1 to S3-3, `docs/sprints/SPRINT3_SPEC.md` §7):** how prices read in practice mode (no currency symbol); how Home's featured and trending markets are chosen. The data attribution Kalshi requires is **resolved**: the licence (§7b) requires "Powered by Kalshi Research", added in Sprint 23.
15. **Superseded 2026-12-16.** The owner requested a new interface. The [design gallery](docs/design/README.md) records the current Flutter screens.
16. **Sprint 4 (S4-1 to S4-4, `docs/sprints/SPRINT4_SPEC.md` §8):** the backend's practice engine: where the ledger lives (**decided 2026-12-18: Firestore**, Sprints 26 to 28) and real sign-in (SMS codes cost money), so trading on staging waits for the owner; quick amounts and per-trade limits (now 10, 50, 100 and 500 points, at least one contract, at most the balance); when the forecast score shows (now from the first resolved forecast); partial sells (Sprint 4 sells the whole position).
17. **Sprint 5 (S5-1 to S5-7, `docs/sprints/SPRINT5_SPEC.md` §8):** alerts and push on the backend (FCM is free; the scheduler and database are new GCP resources); the RevenueCat project, Play subscription products, final Pro prices, SDK keys, webhook and subscription terms; who writes the AI brief (Claude API on the backend costs per brief), its sources and the "not advice" text; referral rewards (partner and CFTC marketing rules) and invite links; session reminder options; alert rules (big move, closing-soon timing, alerts per person, free or Pro); routes to change the email or phone and to ask a fresh code before deletion. Also whether to add `firebase_messaging` and `purchases_flutter` (asked before G7 and G8).
18. **Sprint 7 privacy and listing (S7-4).** Review the [store copy, categories, ratings and screenshots](docs/store/LISTING.md). Owner and counsel to confirm the public HTTPS policy URL, public deletion request route, support contact, retention periods and sharing decisions in the [Play worksheet](docs/store/DATA_SAFETY.md).
19. **Sprint 8.** [Decisions S8-1 to S8-5](docs/sprints/SPRINT8_SPEC.md#5-decisions-before-external-integration) cover storage, delivery, regional policy, deletion and staging.

20. **Sprint 9.** Review [simulation assumptions and release boundaries](docs/sprints/SPRINT9_SPEC.md#3-local-assumptions-for-review) before external use. Live quote permissions, resolution and correction rules, durable storage, limits and retention remain open.

21. **Sprint 10.** Local tests cover account-wide pause (Sprint 12), mutual leaderboard sharing (Sprint 13) and invite replacement and attempt limits (Sprint 14). Establish real alert rules and entitlements, delivery and retry policy, token lifecycle, permission and opt-out handling, referral abuse controls, friend visibility and retention before rollout.
22. **Sprint 11.** Confirm notice retention, store products, provider verification and reconciliation, subscription terms, brief source rights, disclaimer, budget and cadence before rollout (S5-2 and S5-3). Brief source rights now include the Kalshi licence: it bars AI training and text and data mining (§3d, §3e), so confirm with Kalshi and counsel that sending market details to the Claude API for a brief is display use ([data-handling record](docs/partners/kalshi/data-handling-record.md), open item 5).
23. **Resolved by the licence, 2026-12-18.** Build prompt §8 asks for cached data offline. The Kalshi licence (§3b) allows storing and caching only as reasonably necessary for display, so the app keeps market data in memory for seconds and saves none between launches. No long-term archive on the device.
24. **Resolved 2026-12-18: no.** The owner chose to keep request logs on Cloud Logging's free 30 days, not 5 years. Our records for licence §13 are the [data-handling record](docs/partners/kalshi/data-handling-record.md), the git history of both repositories and the Cloud Run revision history.

## 8. Useful facts and gotchas
- **GetX routing:**
  - A redirect loop hangs the app with no error, so keep `test/app/routes/redirect_walk_test.dart` passing.
  - `GetPage.middlewares` must be growable lists, never const.
  - Don't register `/`.
  - The `unknownRoute` redirect never runs.
  - `Get.back()` closes an open snackbar instead of the page (GetX 4.7.3). `GetNavigationService.back()` pops the navigator itself, so never call `Get.back()` directly.
- `Get.toNamed` throws on an unknown extra segment under a parameterised route (for example `/markets/T/extra`). Validate deep links before navigating.
- `GetNavigationService` needs a mounted `GetMaterialApp`. In ViewModel tests, use `FakeNavigationService`.
- AGP 9 needs `buildFeatures { resValues = true }` for the flavour app names.
- `appFlavor` is null under plain `flutter test`.
- In a widget test, a Dio request needs the test clock to move, since it starts with a zero-length timer. Start such work unawaited and pump: awaiting it alone never completes.
- FlutterFire 17 deprecates the FCM token (`getToken`, `onTokenRefresh`) for installation IDs (`register()`, `onRegistered`). The app keeps the token, which the backend's Admin SDK sends to; moving needs the backend's sender first (TODO(backend) in `firebase_push_service.dart`, S5-1).
- RevenueCat names a Play subscription `<product id>:<base plan id>`, so `/config`'s `proProductIds` must list it that way, or the paywall shows nothing.
- The account's Claude usage limit was hit when about seven agents ran in parallel at high effort. Keep parallel work to four to six agents.
- **Build caches can lose files mid-session** (seen 2026-12-17). Thousands of `uri_does_not_exist` errors, or missing files under the pub cache, are fixed by `flutter pub get --enforce-lockfile`. A Gradle `NoSuchFileException` under `~/.gradle/caches/.../transforms` was fixed by moving `~/.gradle/caches`, `android/.gradle` and the Flutter SDK's `packages/flutter_tools/gradle/{.gradle,build}` aside, then running `./gradlew assembleDevDebug` in `android/` to rebuild them.

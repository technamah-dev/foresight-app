# Sprint 5: engagement

Sprint 5 builds what brings people back: alerts with push, the AI brief (Pro), the Pro paywall
with RevenueCat, invite friends with the friends leaderboard, session reminders (Limits) and
Profile and settings. Practice points stay practice points: nothing here buys, moves or rewards
points with money. Branch `sprint-5-engagement`, cut from `sprint-4-trading`; the PR targets
`sprint-4-trading`.

## 1. Files and packages

Packages, each added only with the owner's OK (asked before G7 and G8; nothing before them needs
a package). The owner approved both on 2026-12-13, after G10: `firebase_messaging` 17.1.0 and
`purchases_flutter` 12.2.0.
- `firebase_messaging` (FlutterFire, like `firebase_core` and `firebase_app_check`): push for
  alerts through Firebase Cloud Messaging, which is free. Android 13 and later need the
  notification permission; the app asks when the user turns on an alert, never at launch.
- `purchases_flutter` (RevenueCat): the Pro subscription over Play Billing. Prices come from the
  store through RevenueCat's offering, never from the app. Its key is RevenueCat's public SDK
  key, passed with `--dart-define` per flavour; it is not a secret.

Nothing else: the invite code is copied with Flutter's `Clipboard`, links in a brief are shown
but not opened (as settlement sources in Sprint 3, so no `url_launcher`), and reminders are
in-app dialogs (no local notifications package).

New:
- `lib/data/models/alert.dart`: `Alert`, `AlertType` (priceMove, result, closingSoon,
  priceAbove, priceBelow; the last two are custom alerts, Pro only), `NewAlert`.
- `lib/data/models/ai_brief.dart`: `AiBrief`, `KeyDate`, `BriefSource` (https URLs only).
- `lib/data/models/referrals.dart`: `ReferralSummary`, `LeaderboardEntry`, `Leaderboard`.
- `lib/data/models/limits.dart`: `Limits` (the reminder and the server's options).
- `lib/data/models/pro_offer.dart`: `ProPlan` (monthly, yearly), `ProPackage` (the store's
  price text), `ProOffer`, `PurchaseOutcome` (purchased, cancelled, pending).
- Remote data sources: `alerts_remote_data_source.dart` (alerts and `POST /devices`),
  `ai_brief_remote_data_source.dart`, `referrals_remote_data_source.dart`,
  `limits_remote_data_source.dart`.
- Repositories, an interface and an impl each: `AlertsRepository`, `AiBriefRepository`,
  `ReferralsRepository`, `LimitsRepository`.
- `lib/core/services/push_service.dart`: `PushService` (permission, token, new tokens, opened
  notifications, messages in the foreground), with `FirebasePushService`
  (`firebase_push_service.dart`) for staging and prod, `UnavailablePushService` for dev, and a
  fake for tests.
- `lib/core/services/device_registration.dart`: sends the push token to `POST /devices` after
  sign-in and for every new token, once per token; an opened notification goes to its market.
- `lib/core/services/purchases_service.dart`: `PurchasesService` (offer, buy, restore), with
  `RevenueCatPurchasesService` (`revenuecat_purchases_service.dart`, Android only while iOS
  waits), `UnavailablePurchasesService` (no key) and, for the dev flavour,
  `lib/data/datasources/mock/mock_purchases_service.dart`.
- `lib/app/startup/session_reminder_service.dart`: counts time in the foreground and shows the
  reminder (§4). It lives beside the session expiry listener, not in `core/`, because it reads
  the limits repository and opens a route, and `core/` imports neither.
- Modules, each with binding, view model and view: `profile/`, `alerts/`, `market_alerts/`,
  `ai_brief/`, `pro/`, `referral/`, `limits/`.
- Fixtures: `assets/mocks/alerts/list.json`, `ai_brief/brief.json`, `referrals/summary.json`,
  `referrals/leaderboard.json`, `limits/limits.json`.
- Tests mirroring each file, and `test/flows/engagement_flow_test.dart`.

Changed:
- `account.dart`: `id`, `displayName`, `email`, `phone` and `region` (shown in Profile, never
  logged or sent to analytics); the account data source and repository gain `updateDisplayName`.
- `app_config.dart`: `proProductIds`, and `disclosures.subscriptionTerms` (the paywall's legal
  copy, from the server).
- `env.dart`: `REVENUECAT_ANDROID_KEY`, empty by default.
- `app_failure.dart`, `app_exception.dart`, `error_mapper.dart`: `ProRequiredFailure` (403
  `pro_required`) and refusals with their own message keys (§3).
- `app_routes.dart`: `marketAlerts` (`/markets/:ticker/alerts`) and `marketAlertsOf`.
- Market detail: a bell in the app bar opens the market's alerts.
- Portfolio: "Invite friends" beside the forecast score, as in the wireframe.
- `mock_routes.dart`: the new routes. `POST /alerts`, `PATCH /me` and `PUT /limits` echo the
  request; after a mock purchase, `/me` answers `isPro: true` (dev only).
- `redactor.dart`: push tokens are masked, like UUIDs.
- `analytics_service.dart`: the events in §5.
- `app_pages.dart`: the six placeholder routes become real, plus `marketAlerts`.

## 2. Backend status

The staging BFF answers every Sprint 5 route with a 501 stub
(`../foresight-backend/src/routes/stubs.ts`), as it did for `/practice/*`. So Sprint 5 builds
and tests the app against the contract in §3 over the dev mock, as Sprint 4 did. On staging the
screens show their error states until the backend stores alerts and device tokens, runs the
alert checks, sends pushes, takes RevenueCat's webhook and writes briefs (S5-1 to S5-3). Sign-in
is still a stub there too (S4-1).

## 3. Contract

Prices are decimal strings in `Price`'s format. The server decides who is Pro, which alerts fire
and what a brief says; the app shows what it returns.

- `GET /me` is unchanged; the app now also reads `id`, `displayName` (null until set), `email`,
  `phone` and `region`. `PATCH /me {displayName}` → the account; 400 `invalid_display_name`. A
  display name is 2 to 30 characters after trimming, with no control characters.
- `GET /alerts` → `{items: [{id, ticker, type, threshold, createdAt}]}`. `type` is
  `price_move` (a big move, by the server's rule; the app shows no number), `result`,
  `closing_soon`, `price_above` or `price_below`. `threshold` is the Yes price for the last two
  and null otherwise.
- `POST /alerts {ticker, type, threshold?}` → 201, the alert. Errors: 400 `invalid_alert`, 403
  `pro_required` (a custom alert without Pro), 409 `alert_exists`, 409 `alert_limit`.
- `DELETE /alerts/{id}` → 204. A 404 counts as deleted.
- `POST /devices {token, platform: "android"|"ios"}` → 204. The server drops an account's tokens
  at sign-out and deletion.
- Push data: `{type: "alert", ticker}`. The server writes the notification's title and body. The
  app reads only `ticker`, and only when `Validators.isMarketTicker` accepts it.
- `GET /ai-brief/{ticker}` → `{ticker, summary, keyDates: [{date, label}], sources: [{title,
  url}], disclaimer, generatedAt}`, all plain text. `disclaimer` is the server's versioned legal
  copy ("not advice"); a brief without one is rejected. 403 `pro_required`; 404
  `brief_unavailable`.
- `GET /referrals` → `{code, joinedCount, rewardNote}`. `code` is 6 to 12 capital letters and
  digits. `joinedCount` counts friends who joined with it (the app only copies the code, so no
  one can count invitations). `rewardNote` is server copy, null while there is no reward
  (S5-4).
- `POST /referrals/redeem {code}` → 204. Errors: 400 `invalid_code`, 409 `already_redeemed`,
  409 `own_code`. This route is new: build prompt §7 has no way to use a friend's code, so the
  backend adds it.
- `GET /leaderboard/friends` → `{entries: [{rank, displayName, brier, resolvedCount, isYou}]}`:
  the user and their friends (people who used their code, or whose code they used), the best
  forecast score first. Someone with no resolved forecast has `rank` and `brier` null and comes
  last.
- `GET /limits` → `{sessionReminderMinutes, reminderOptions}`: the reminder (null is off) and
  the minutes the server allows. `PUT /limits {sessionReminderMinutes}` → the limits; 400
  `invalid_limits`.
- Pro: `/config` lists `proProductIds`, and the paywall shows only RevenueCat packages for those
  products, named as RevenueCat names them (a Play subscription is `<product id>:<base plan
  id>`), and only the offering's monthly and annual packages. RevenueCat's app user id is the account `id`, which is opaque (never the email or
  phone). The server learns of a purchase through RevenueCat's webhook and sets `isPro`; the app
  reads `/me` again after a purchase or a restore and never decides Pro itself.

## 4. Screens

- **Profile and settings** (the Profile tab, screen protected as now): the display name (edit),
  the email or phone, the region; Pro ("Pro is on", or Get Pro); Alerts, Invite friends, Session
  reminders, App lock (a switch on the existing `AppLockService`, shown only when biometrics
  are available) and Delete account (Sprint 2). Sign out and Sign out of all devices, each
  confirmed first, then Welcome.
- **Alerts** (`/alerts`): the user's alerts with the market title (`MarketTitles`) and what
  each watches ("Big price moves", "Result", "Closing soon", "Yes at 60 or more", "Yes at 40 or
  less"), each with Delete; a tap opens the market. While notifications are off, a note says so
  and offers to turn them on. Empty: "No alerts yet" with Browse markets.
- **Market alerts** (`/markets/:ticker/alerts`, from the bell on Market detail): switches for
  price moves, result and closing soon (on sends `POST`, off sends `DELETE`; a failure puts the
  switch back and says why). Custom alerts (Pro): Yes at or above, or at or below, a price, with
  Add, and the market's custom alerts with Delete; without Pro, the section opens the paywall.
  The first alert asks for the notification permission; if it is refused, alerts are still
  saved and the note says notifications are off.
- **AI brief** (`/markets/:ticker/brief`, Pro only through `ProMiddleware`): the market title,
  "Why the odds moved" (the summary), key dates, sources (title and host), the disclaimer, and
  when it was written. 403 (Pro has ended) replaces the page with the paywall; 404 says there
  is no brief for this market yet.
- **Pro paywall** (`/pro`): what Pro adds (AI briefs, custom alerts), the monthly and yearly
  packages with the store's price text, Subscribe, Restore purchases, and the subscription terms
  from `/config`. No store key, no listed product or no terms: "Pro isn't available yet." After a
  purchase or restore it reads `/me` up to three times, two seconds apart: Pro on says "You have
  Pro" and goes back; still off says the purchase is being confirmed. A cancelled purchase
  changes nothing. Someone who has Pro sees "Pro is on" and no buy buttons.
- **Invite friends** (`/invite`): the code with Copy, how many friends joined with it, the
  reward note when the server sends one, "Have a friend's code?" with a field and Redeem, and the
  friends leaderboard (rank, name, forecast score, resolved forecasts; the user's row marked
  "You"). With no friends yet: "Invite friends to compare forecasts."
- **Limits** (`/limits`): session reminders, Off or one of the server's options ("Every 30
  minutes"), saved with `PUT /limits`. The Phase 2 limits stay hidden.
- **Session reminder:** while signed in, the app counts time in the foreground. When it reaches
  the chosen minutes, a dialog says how long the session has lasted, with OK and Session
  reminders. The count pauses in the background and starts again after 30 minutes away (S5-5).
- **Push:** permission is asked when the user turns on an alert, never at launch. With
  permission, the token goes to `POST /devices` after sign-in and whenever it changes. A tapped
  notification opens its market; one that arrives while the app is open shows a snackbar with
  View.

## 5. Analytics

Plain strings only: no names, codes, tokens, prices or amounts.
- `AlertCreated(ticker, type)`, `AlertDeleted(type)`.
- `AiBriefViewed(ticker)`.
- `PaywallViewed(source)` (home_banner, brief_teaser, custom_alert, profile),
  `ProPurchased(plan)`.
- `InviteCodeCopied()`, `ReferralRedeemed()`.
- `SessionReminderShown(minutes)`.

## 6. Security

- Push data is untrusted: the app uses only a valid ticker, and the route's middlewares still
  apply. Push tokens are never logged.
- RevenueCat gets the public SDK key and the opaque account id only. Pro comes from the server,
  which also gates the AI brief.
- Brief, reward and leaderboard text is shown as plain text. Source links must be https and are
  never opened.
- Display names, referral codes and alert thresholds are checked before sending; tickers as in
  Sprint 3.
- Profile stays screen protected; the email and phone are never logged or sent to analytics.
- The mock store, the fake push service and the mock Pro state are dev only, like the mock API.

## 7. Tests

- Models: strict parsing (alert types and thresholds, https sources, codes, reminder options).
- Data sources and repositories: paths, bodies, error codes and the new failures.
- Services with fakes: one registration per token, an opened notification routed to a valid
  market only, purchase outcomes and the `/me` rereads, reminder timing with fake time.
- View models and views in every state at 100% and 200% text, with the guidelines.
- Flow (`test/flows/engagement_flow_test.dart`): Profile tab → Get Pro → subscribe (mock store)
  → Market detail → AI brief; Market detail → bell → a result alert → Alerts → delete; Invite
  friends → copy → leaderboard; Limits → every 30 minutes → the reminder after 30 minutes.

## 8. Open questions

- **S5-1** Alerts and push on the backend: storing alerts and device tokens, a scheduled check
  for price moves, results and close times, and sending through FCM with the Firebase Admin SDK.
  FCM is free, but the scheduler and the database are new GCP resources, so the owner decides.
  Until then, alerts work in the dev flavour only. iOS push (APNs) waits for iOS.
- **S5-2** Pro: the RevenueCat project, the Play Console subscription products and their final
  prices (context §10, question 4), the public SDK key per flavour, the product ids for
  `/config`, the webhook that sets `isPro`, and the subscription terms from counsel. Until then
  staging and prod say "Pro isn't available yet", and the dev flavour uses a mock store whose
  prices read `[TODO: price]`.
- **S5-3** The AI brief: the backend writes it (Claude API, per the context file), which costs
  money per brief. How often it is written, which news and data sources it may cite (the Kalshi
  licence forbids redistributing its data), and the "not advice" text from counsel.
- **S5-4** Referrals: any reward must follow partner and CFTC marketing rules, so Sprint 5 shows
  none unless the server sends a note. Codes are entered on the Invite screen; entering one at
  sign-up, invite links (they need a domain and verified app links) and a share sheet come
  later if wanted.
- **S5-5** Session reminders: the options come from the server (15, 30 and 60 minutes in the
  fixture), and a session starts again after 30 minutes away.
- **S5-6** Alert rules on the server: what counts as a big price move, how soon "closing soon"
  fires, how many alerts one person may have, and whether price moves, results and closing soon
  stay free (the build prompt makes only custom alerts Pro).
- **S5-7** Account security on the backend: changing the email or phone, and a fresh one-time
  code before account deletion (the TODO in `account_deletion_view_model.dart`), need routes
  that are not in the contract yet. Until then Profile shows the contact without editing it, and
  deletion asks for the biometric or passcode check only.

## 9. Not in this sprint

- Phase 2 limits (deposit cap, max per trade, break, self-exclusion): Sprint 6 shells.
- Privacy policy and terms links, managing the subscription in the store, and the analytics
  consent switch: Sprint 7, since they need the URLs (S2-2), `url_launcher` and the analytics
  provider.

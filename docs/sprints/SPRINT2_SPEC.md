# Sprint 2 spec: onboarding

Project: Foresight, `/Users/dhruvin/TechNamah/Technamah_Products/PolyMarket`. Flutter 3.47.5,
Dart 3.13.4. Written on 2026-12-12.

Branch `sprint-2-onboarding`, cut from `sprint-1-core-security`. The owner decided on 2026-12-12
to stack sprints, so the PR targets `sprint-1-core-security` until PR #2 is merged.

Scope (build prompt §6 and §13): Welcome, Sign up, OTP, Region check, Age and risk, consent
storage and account deletion. A launch step loads the server state of a restored session before
the first real screen.

## 1. Packages

None. `intl`, `uuid`, `get`, `mocktail` and `fake_async` already cover this sprint.

## 2. Decisions

- **Launch route.** The session keeps server flags in memory only, so after a restart every
  signed-in user would look un-onboarded. A guard-free `/launch` route becomes the initial route.
  `LaunchViewModel` sends signed-out users to Welcome, and asks `OnboardingFlow` where everyone
  else goes. A verified sign-in code also goes to Launch, so a fresh sign-in and a restart take
  the same path.
- **`OnboardingFlow`** (a use case: it spans the eligibility and account repositories and the
  session) decides the next route and applies the server state to the session:
  1. Eligibility check. Practice not allowed → Region check, which shows the blocked state.
  2. `GET /me`. Applies `hasAcceptedCurrentDisclosures`, `isPro` and `isRealMoneyEligible`.
  3. Disclosures not accepted → Region check if real money is not available (the wireframe's
     step 04 explains practice mode first), otherwise Age and risk. Accepted → Home.
- **Sign in and sign up are one flow.** The server says whether the user is new (`isNewUser`).
- **Social sign-in (Apple, Google) is not built.** It needs OAuth clients, the Apple service ID
  and backend token checks, none of which exist. The buttons stay hidden; open question S2-1.
- **Device location is not sent.** Phase 1 eligibility uses the server's IP check. Precise
  location belongs to the Phase 2 eligibility gate (Sprint 6).
- **Legal copy comes from `GET /config`** (`disclosures`: version and the two texts), as the build
  prompt asks ("versioned server config"). The fixtures hold `[TODO: ...]` placeholders. The app
  shows whatever the server sends and never bundles legal text.
- **Age.** The user enters a date of birth. The minimum age comes from the eligibility response
  (`minimumAge`, default 18 when absent). The app checks it locally for fast feedback; the server
  checks again and answers 422 with field `dateOfBirth`.
- **Consents.** `POST /me/consents` sends only the disclosure version; the server stamps the
  time, because a client clock cannot be trusted.
- **Account deletion** is reachable from the blocked-region and under-age states now, and from
  Profile in Sprint 5. After `DELETE /me` the app signs out locally (the logout call may fail
  because the account is gone; sign-out tolerates that). Before the call the user ticks "I
  understand", confirms a dialog, and passes biometrics or the device passcode (build prompt §9);
  on a device with neither, the dialog is the last check. Server step-up (a fresh one-time code
  before deletion) moves to Sprint 5 with contact-detail changes, because it needs a backend
  contract.
- **Navigation that replaces the stack is not awaited.** GetX completes the future of
  `offAllNamed` only when the new route is popped, so a view model that awaits it stops there
  (the "account deleted" message never showed).
- **iOS first-run marker** (open question 8) waits for iOS work to resume.
- **Analytics.** `AnalyticsService` with typed events and no personal data. The provider is not
  chosen (`TODO(owner)`), so the implementation only logs event names in debug builds.
- **Dev mock data is static.** `GET /me` always reports the disclosures as not accepted, so in the
  dev flavour Age and risk returns after a restart. Within a run the repository keeps the accepted
  state.

## 3. Backend contract additions (the BFF must implement these)

| Call | Body | Answer |
| --- | --- | --- |
| `POST /auth/otp/request` | `{"channel": "phone" \| "email", "destination": "..."}` | `{"resendAfterSeconds": 30}` |
| `POST /auth/otp/verify` | `{"channel", "destination", "code"}` | tokens and `isNewUser`; a wrong or expired code is 422 with field `code`; too many tries is 429 |
| `POST /eligibility/check` | `{}` | adds `minimumAge` (int) |
| `GET /config` | none (public) | adds `disclosures: {version, howContractsWork, riskDisclosure}` |
| `PATCH /me` | `{"dateOfBirth": "YYYY-MM-DD"}` or `{"notifyRealMoney": true}` | the account; under age is 422 with field `dateOfBirth` |
| `POST /me/consents` | `{"kind": "risk_disclosure", "version": "..."}` | `{"disclosures": {currentVersion, acceptedVersion, acceptedAt}}` |
| `DELETE /me` | none | 204 |

## 4. Files

New (`lib/`):
- `core/utils/validators.dart`: email, E.164 phone, 6-digit code, age on a date.
- `core/services/dialog_service.dart`: `DialogService` (confirm, showMessage) and the GetX
  implementation.
- `core/services/analytics_service.dart`: `AnalyticsEvent` (sealed, no personal data),
  `AnalyticsService`, `DebugAnalyticsService`.
- `data/models/`: `account.dart` (with `Disclosures`), `eligibility.dart`, `app_config.dart`,
  `otp_challenge.dart` (with `OtpChannel`, `OtpDestination`).
- `data/datasources/remote/`: `auth_remote_data_source.dart`, `account_remote_data_source.dart`,
  `eligibility_remote_data_source.dart`, `config_remote_data_source.dart`.
- `data/repositories/`: `auth_repository.dart`, `account_repository.dart`,
  `eligibility_repository.dart`, `config_repository.dart`; implementations in
  `data/repositories/impl/`. Short in-memory caches: account and eligibility 1 minute, config 10
  minutes; every cache is cleared on sign-out and expiry.
- `domain/onboarding_flow.dart`: `OnboardingFlow`.
- `app/widgets/`: `primary_button.dart`, `practice_disclaimer.dart`, `state_views.dart`
  (`LoadingView`, `ErrorView`), `otp_code_field.dart`.
- `modules/launch/`, `modules/welcome/`, `modules/sign_up/`, `modules/otp/`,
  `modules/region_check/`, `modules/age_risk/`, `modules/account_deletion/`: binding, view model
  and view each.
- `assets/mocks/account/consents.json`.

Changed: `app/routes/app_routes.dart` and `app_pages.dart` (launch route, real pages),
`app/app.dart` (initial route), `app/bindings/initial_binding.dart` (repositories, flow, dialog,
analytics), `app/startup/app_services.dart` if needed, `app/translations/en_us.dart`,
`data/datasources/mock/mock_routes.dart` (PATCH /me, consents, DELETE /me), the eligibility and
config fixtures, `test/helpers/test_initial_binding.dart`, README, `project_status.md`.

## 5. Screens

All strings through `'key'.tr`; touch targets at least 44; 200% text scale scrolls instead of
overflowing; practice disclaimer wherever points are mentioned; never suggest a VPN.

- **Launch:** a centred progress indicator; on failure an error with Retry and Sign out.
- **Welcome:** name, tagline, practice disclaimer, "Get started" and "I already have an account"
  (both open Sign up).
- **Sign up:** Phone or Email toggle; phone has a country code (default +91) and a number; email
  field; "Send code"; a terms line with `[TODO: ...]` links. Invalid input shows an inline error.
- **OTP:** six-digit field that submits when full; the masked destination; resend with a
  countdown from `resendAfterSeconds`; wrong code, rate limit and network errors inline. Opened
  without a destination (a deep link), it shows "start again".
- **Region check:** loading; blocked ("not available in your region", Sign out and Delete
  account); practice only (explains practice mode, "Notify me when real money is available",
  Continue); real money available (Continue; Phase 1 still trades points); failure with Retry.
- **Age and risk:** the two server texts, a date-of-birth picker, an "I understand" checkbox and
  Continue (enabled only when all are valid). Under the minimum age: an inline message and a
  Delete account link. Saves the date of birth, then the consent, then goes Home.
- **Account deletion:** what is deleted, an "I understand" checkbox, a destructive button with a
  confirmation dialog, then biometrics or the device passcode; on success sign out, Welcome, and
  a "your account was deleted" message.

## 6. Tests (build prompt §11)

- Unit: validators; every model's `fromJson` (good and malformed input); data sources against
  `MockApiInterceptor` and a fake `ApiClient`; repositories (each `AppException` maps to its
  failure, caches and their reset); `OnboardingFlow` (every branch); every view model (each
  `ViewState` transition and navigation); `DialogService` and `AnalyticsService`.
- Widget: every screen in each state; goldens for `PrimaryButton`, `PracticeDisclaimer` and
  `ErrorView`.
- Flow: the whole onboarding with mock data (Launch → Welcome → Sign up → OTP → Region check →
  Age and risk → Home), and account deletion back to Welcome.
- `redirect_walk_test.dart` must still pass with the launch route.
- Every screen is also pumped at 200% text, where an overflow fails the test.
- Every translation key the code names exists in English (`keys_used_test.dart`).
- Coverage: at least 80% for view models and repositories (aim for 100%).

## 7. Open questions

- **S2-1** Social sign-in: create the Google OAuth clients and the Apple service ID, and decide
  how the backend verifies the tokens.
- **S2-2** The terms of service and privacy policy URLs (placeholders until counsel provides
  them).
- **S2-3** The legal texts for "how contracts work" and the risk disclosure, and their version.
- **S2-4** The minimum age per region (the server sends it; the default is 18).

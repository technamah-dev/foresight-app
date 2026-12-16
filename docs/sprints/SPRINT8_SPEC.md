# Sprint 8 · Authentication and accounts

16 December 2026 · Phase 1 practice mode · Local integration

## 1. Files and dependencies

J0 adds this plan and updates [project_status.md](../../project_status.md) on
`sprint-8-auth-accounts`, stacked on `sprint-7-hardening` at `5af214a`.
The sibling repository `technamah-dev/foresight-backend` was inspected at
`13295cd` on main. Start its implementation branch from updated backend main
at J1. Keep each repository's changes and reviews separate.

| Repository | Planned implementation changes |
| --- | --- |
| Backend | Update src/server.ts, src/config.ts, src/lib/errors.ts and src/routes/stubs.ts. Add src/routes/{auth,account,eligibility,config}.ts, src/auth/ for challenge and session services, src/accounts/ for profile and consent, src/storage/ for transactional adapters and migrations. Add corresponding tests under test/ and document local setup. |
| Flutter | Keep [endpoints](../../lib/core/network/api_endpoints.dart), [remote sources](../../lib/data/datasources/remote) and models as the compatibility baseline. Add contract cases under test/data and flows under test/flows. Update error handling, account deletion and session handling only where J1 identifies a contract change. |

No new packages, infrastructure, secrets or spending in J0. Use existing Fastify,
TypeScript, Vitest and flutter_test for J1. Identify any storage or delivery
driver, exact version, purpose and cost before changing either lockfile.
Use isolated local fakes until the owner approves the relevant providers.

## 2. Outcome and boundaries

A new adult can sign in by email or phone code, pass regional checks,
accept current disclosures, reach Home, edit a display name, restore a
session, sign out and request account deletion against the backend.
A returning user sees revised disclosures before proceeding.

The original 11 operations now have local handlers plus one new deletion-code route.
The normal server entry point keeps the original 501 responses until external integration. Preserve health, market and WebSocket routes.
Leave social sign-in, practice balances and execution, Pro, referrals,
notifications and all real-money paths out of scope. Keep real-money flags
false for everyone. No live deployment or store submission is authorized by J0.

## 3. Client contract

Paths are relative to `/v1`. Public means no user bearer token. App Check
is independent of session authentication. All account and eligibility routes
require a valid session. Use [Sprint 2 §3](SPRINT2_SPEC.md) and the actual
[onboarding flow](../../lib/domain/onboarding_flow.dart) as the starting point.

| Method and path | Request and expected result |
| --- | --- |
| GET /config | Public. Return featureFlags including realMoneyTrading=false, minAppVersion, attributionText, proProductIds and disclosures with version, howContractsWork and riskDisclosure. Use approved content only outside tests. |
| POST /auth/otp/request | Public. Accept channel (email or phone) and destination. Return resendAfterSeconds without revealing whether an account exists. |
| POST /auth/otp/verify | Public. Accept channel, destination and six-digit code. Return accessToken, refreshToken, expiresIn in seconds and isNewUser. |
| POST /auth/refresh | Accept refreshToken alone. Rotate it and return the same token fields. Reject invalid, expired or revoked refresh credentials with 401. |
| POST /auth/logout | Accept refreshToken alone. Revoke the session. Success 204. |
| POST /auth/logout-all | Accept refreshToken alone. Revoke all sessions belonging to its verified owner. Success 204. |
| POST /eligibility/check | Send an empty object. Return practiceAllowed, realMoneyAllowed=false, reasons and minimumAge from server policy. |
| GET /me | Return id, displayName, email, phone, region, isPro and disclosures with currentVersion, acceptedVersion and acceptedAt. Match nullable values in [Account](../../lib/data/models/account.dart). |
| PATCH /me | Accept one supported change per request, dateOfBirth (YYYY-MM-DD), notifyRealMoney=true or displayName. Return the updated account. Reject edits to identity, region, permissions or entitlements. |
| POST /me/consents | Accept kind=risk_disclosure and version. Verify eligibility, age and current version. Record server time and return the nested disclosures object. |
| POST /me/deletion-code | Send an empty object with the signed-in session. Return resendAfterSeconds. Use only the account’s verified contact. |
| DELETE /me | Send code in the JSON body. Require a fresh deletion-only challenge for this session family, then remove synthetic records and revoke all sessions atomically. Return 204. |

The [token client](../../lib/core/network/auth_token_api.dart) deliberately sends
no bearer on refresh or logout. The [error mapper](../../lib/core/errors/error_mapper.dart)
reads error.code and error.fields. Keep safe message and requestId fields. Return
422 with field names for incorrect or expired codes and invalid profile fields,
429 for throttling and 401 for invalid session credentials. Never echo input.
Enforced App Check now sends 403 integrity_check_failed. Flutter also accepts
the legacy 401 app_check_failed without rotating tokens. A policy refusal uses
403 region_not_allowed. A normal blocked eligibility result uses 200 with
practiceAllowed=false so the app can explain the restriction.

## 4. Delivery sequence and acceptance

1. **J1 · Contract tests.** Record sanitized request and response examples for all 11 routes. Exercise Fastify injection and parse the same fixtures with Flutter. Cover error mapping, refresh behavior and stale disclosure versions. Define deletion verification, account cleanup and session revocation semantics before enabling deletion.
2. **J2 · Storage.** Define accounts, unique verified contacts, challenges, session families and consent history. Use an injectable clock and transactional store. Test concurrent creation, atomic consumption, isolation, migration, restart and rollback. Use local synthetic records until storage and retention are approved.
3. **J3 · OTP.** Normalize destinations consistently with the app. Rate-limit requests and attempts across instances. Expire challenges and invalidate superseded codes. Verify once before creating an account. Test resend, wrong code, expiry, concurrent verification and provider failures. Never return codes via the API or logs. Keep fake delivery test-only.
4. **J4 · Sessions.** Issue short-lived access credentials, approximately 15 minutes per the build prompt. Store protected refresh-token verifiers and rotate once atomically. Verify replay handling, concurrent refresh, single-device and all-device logout, and revocation on deletion. Confirm one user's delayed responses cannot update another session.
5. **J5 · Configuration and eligibility.** Evaluate region server-side using trusted deployment metadata. Do not collect precise device location. Check minimum version, blocked and unknown regions, and adult thresholds including birthday boundaries. Fail closed when required policy is unavailable. Confirm disabled real-money access even for an otherwise eligible account.
6. **J6 · Account and consent.** Enforce ownership, profile validation and server-side age checks. Confirm that repeating the same consent is safe, stale versions require renewed consent and a blocked user never reaches Home. Test display-name reads after restart.
7. **J7 · Deletion and privacy.** Require approved fresh verification bound to the account and action. Verify cancellation, replay rejection, retries after partial failure, session revocation, deletion or approved retention of records, and downstream device cleanup. Leave deletion disabled until the contract and controls are in place. Reconcile the [privacy worksheet](../store/DATA_SAFETY.md).
8. **J8 · Integration.** Run both OTP channels with test delivery through a local backend and Flutter, including cold launch, restored login, invalid code, blocked region, revised terms, profile edits, two devices and deletion. Verify the production configuration cannot select test delivery. Test existing markets and protected routes for regressions.
9. **J9 · Review.** Run tool/check.sh in both repositories, record results and unresolved release gates, update the handover and open separate draft PRs for changed repositories. Use an approved isolated staging environment only after configuration and cost review. Roll back by disabling new account traffic and restoring the previous compatible service revision. Preserve revocations and deletion records.

## 5. Decisions before external integration

| Decision | Required before |
| --- | --- |
| S8-1 · Owner approves persistent storage, region, cost ceiling and migration approach. | Provisioning, driver selection and persistent integration tests |
| S8-2 · Owner approves email and SMS providers, supported countries, quotas, abuse controls and test destinations. | Any external delivery or paid traffic |
| S8-3 · Owner and counsel supply regional eligibility, age thresholds, attribution, disclosure versions, terms and privacy links. | Serving real users |
| S8-4 · Owner and backend agree error codes, session lifetimes, deletion verification, retention schedule and provider cleanup. | Finalizing the affected contracts and enabling deletion |
| S8-5 · Confirm staging isolation, trusted region source, App Check enforcement, client signing and host policy. | Remote testing and production rollout |

## 6. Implementation and verification

The owner approved temporary Node 24 SQLite and a provisional local contract.
The [backend review](https://github.com/technamah-dev/foresight-backend/pull/1)
covers the migration and credential services under src/accounts, the routes
under src/routes/accounts.ts and the test-only injection in src/server.ts.
No package or lockfile changed. Tests use a synthetic clock and policy,
five-minute codes with five attempts, 15-minute access and rotating refresh
within a provisional 30-day family lifetime. Throttle digests expire separately.
No production retention period is implied.

- Run `tool/check.sh` in both repositories. The backend suite covers concurrent consumption, restart, expiry, replay, policy failures, consent changes and deletion rollback.
- With the sibling backend branch checked out and existing dependencies installed, run `flutter test tool/accounts_loopback_test.dart` in the app. It compares [wire examples](../../test/contracts/accounts.json) and starts Fastify on loopback for each channel. It uses private temporary delivery and in-memory test secure storage. The Flutter service and onboarding layers use HTTP. Screen navigation is verified separately by widget tests.
- The [privacy worksheet](../store/DATA_SAFETY.md) and [security review](../security/MASVS_REVIEW.md) distinguish tested local cleanup from unverified external systems.

S8-1 through S8-5 remain open for external use. No staging change, paid traffic,
production account, real-money access or store submission is part of this review.

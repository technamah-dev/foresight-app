# Foresight · Google Play Data safety draft

15 December 2026 · Sprint 7 I5 · Android package `com.technamah.foresight` · Phase 1

**Hold submission.** This worksheet describes the intended practice release and the client requests in this repository. The [production configuration](../../lib/core/config/env.dart) still points at staging, where account, eligibility, practice and other services remain incomplete. Mock responses establish neither production retention nor deletion. Reconcile this draft with the signed build, server logs, vendors and all distributed variants of this package. See [Google Play’s form instructions](https://support.google.com/googleplay/android-developer/answer/10787469?hl=en).

## Console answers

| Question | Proposed answer and remaining check |
| --- | --- |
| Does the app collect or share listed data? | **Yes.** Include off-device requests to the backend and SDKs, even if the app itself keeps no local copy. |
| Is all collected data encrypted in transit? | **Yes, pending release verification.** The app uses HTTPS and WSS. [Android](../../android/app/src/main/AndroidManifest.xml) disallows cleartext. Verify the final host and every SDK path before attesting. Certificate pinning is separately pending S7-3. |
| How are accounts created? | Username and other authentication. An email address or phone number plus a one-time code creates or accesses an account. No password or enabled social login. The user types the code. The app does not read messages. |
| Can users request deletion? | In-app path implemented. Do not claim end-to-end deletion until the production and web paths below work. No separate general data-only deletion workflow or automatic retention window is confirmed. |
| Independent security assessment | No Play assessment badge claimed. The [internal review](../security/MASVS_REVIEW.md) is an engineering review. |
| Privacy policy | [TODO: URL] Owner and counsel must publish the policy and supply the same public HTTPS URL for the app and Play. Set [`PRIVACY_POLICY_URL`](../../README.md#privacy-and-store-disclosures) before building. |

## Data types

Each row proposes **Collected = Yes** for the stated scope. Use **Processed ephemerally = No** unless the backend and vendor review confirms memory-only handling for the live request, including logs, traces and backups. The table flags choices that depend on configuration. See the [remote sources](../../lib/data/datasources/remote) and [endpoint list](../../lib/core/network/api_endpoints.dart).

| Play category and type | Required or optional | Purpose and evidence |
| --- | --- | --- |
| Personal info · Email address and Phone number | Each optional if both methods remain available to every user. One is required. | Account management, app functionality and security. OTP request and verification send the chosen destination. Confirm delivery providers and retention. |
| Personal info · User IDs | Required | Account management, app functionality and security. Account ID, authenticated session, referral identifiers and the ID used for Pro. Local tests also store keyed digests of retired codes and per-account attempt counters until account deletion. Confirm retention before rollout. |
| Personal info · Name | Optional | Account management and app functionality. The local test leaderboard shows display name, score and resolved forecast count to direct friends when both opt in. Confirm the production audience and default before rollout. |
| Personal info · Other info | Required | App functionality and compliance. Date of birth for the age gate, disclosure version and account eligibility. |
| Location · Approximate location | Required for the intended region check | App functionality and compliance. The [eligibility request](../../lib/data/datasources/remote/eligibility_remote_data_source.dart) has no coordinates. The server is intended to derive a country from IP. Confirm storage, logging and provider use. |
| Contacts · Contacts | Optional, subject to how friends are linked | App functionality. Redeeming a code links the two accounts. Replacing the invite code or turning off leaderboard sharing preserves this link. No address book permission. Verify the stored relationships and whether invitees can be added automatically. |
| App activity · App interactions | Required for core requests | App functionality. Market detail, candles and ticker subscriptions reveal markets viewed. Check request retention and any downstream forwarding. |
| App activity · In-app search history | Optional | App functionality. [Market search](../../lib/data/models/market_query.dart) sends `q` in the request URL. Check proxy and Cloud Run logs before considering ephemeral processing. |
| App activity · Other actions | Required for the disclosure acknowledgement. Trading and preferences are optional. | App functionality and compliance. Practice orders, outcomes, scores, saved markets, in-app notification history, read status and account-wide push preference, alerts, thresholds, reminder settings, referrals and the availability notification request. Add Developer communications if sending feature updates. Review marketing use separately. |
| Device or other IDs | Required where automatic SDK collection runs | App functionality and security. Firebase installation identifiers, messaging tokens and app/device attestation. Sending a token to Foresight for alerts is permission-dependent. SDK startup can occur earlier. |
| Financial info · Purchase history | Conditional on enabling RevenueCat. Its guide specifies required collection when enabled. | App functionality and Analytics for Pro purchases and restores. Check product, transaction and entitlement records, including prior purchases. Practice points have no cash value. |

## Sharing and SDK review

**Shared remains unconfirmed.** For each row, propose No only for first-party use or a documented exception. Confirm each processor acts solely on Foresight’s instructions. Where a recipient uses data independently, record the affected types as shared and select its actual purposes. Check the following before filing.

- **Backend and friends.** Review hosting, logs, email/SMS providers and market-data forwarding. Verify whether display names, relationships and scores become visible to others by default. Document user expectations and any applicable user-initiated disclosure exception. An optional name alone does not establish an exception.
- **Firebase on Android.** [Startup](../../lib/app/startup/app_services.dart) enables App Check with Play Integrity in release. [Device registration](../../lib/app/startup/push_notifications.dart) checks sign-in and notification permission before posting token and platform to `/devices`. [FCM auto-initialization](https://firebase.google.com/docs/reference/android/com/google/firebase/messaging/FirebaseMessaging) can create a token independently. Check installation IDs, app version, SDK metadata and attestation data against [Firebase’s disclosures](https://firebase.google.com/docs/android/play-data-disclosure) and [Play Integrity](https://developer.android.com/google/play/integrity/terms). Confirm console options for environment details, diagnostics and delivery metrics.
- **Pro.** [RevenueCat](../../lib/core/services/revenuecat_purchases_service.dart) runs with an Android key and an opaque account ID. Verify IP-derived country, store transaction history and enabled integrations using [RevenueCat’s Play guide](https://www.revenuecat.com/docs/platform-resources/google-platform-resources/google-plays-data-safety). The app never requests payment card or bank details. Revisit consent for any optional analytics before activation.
- **Other telemetry.** [freeRASP](../../lib/core/security/rasp_service.dart) lacks the required configuration. Before enabling it, review Talsec telemetry, device identifiers, diagnostics, threat signals and recipients. App analytics only logs event names outside release. No configured crash reporter, advertising integration or marketing campaign was found. Reassess on provider changes.
- **Local and excluded data.** [Secure storage](../../lib/core/security/secure_storage_service.dart) holds tokens, expiry and lock settings. OS authentication returns an outcome, without providing biometric templates. No precise location, contact import, message access, identity documents, bank transfers or real-money trading in Phase 1. Reassess before enabling Phase 2.

## Deletion and publication checks

Sprint 15 local tests return a count of other sessions without identifiers, device names or locations. Ending those sessions removes associated refresh tokens, pending deletion challenges, device bindings and queued pushes. The current sign-in and account history remain.

Sprint 8 local tests use a separate deletion code sent to the verified contact. The code is bound to the signed-in session and submitted in the deletion request body. Synthetic profiles, consent history and sessions are removed together. Temporary keyed rate limits expire separately. No live delivery, device vendor, production retention or backup deletion was tested.

1. Exercise Profile → Delete account, including cancellation, failure, successful `DELETE /me`, sign-out and session invalidation. Blocked-region and underage screens also offer deletion. Verify backend reauthentication, removal of stored device mappings, downstream erasure and backup expiry. Local token removal alone cannot establish erasure.
2. **[TODO: public account deletion URL]** Provide a working web request route that identifies Foresight and its developer, works without reinstalling the app, and explains what is deleted, what is retained, why and for how long. Test it signed out. See [Google Play’s deletion requirements](https://support.google.com/googleplay/android-developer/answer/13327111?hl=en).
3. **[TODO: support contact, retention schedule and response times]** Owner and counsel to approve support, identity verification, access, export and deletion procedures, including how Pro subscriptions are managed.
4. Check the signed production build with notifications denied and allowed, and with the final store and security configuration. Reconcile actual traffic and SDK versions with this table and the published policy. No store form has been submitted.

## iOS cross-check

The [Runner manifest](../../ios/Runner/PrivacyInfo.xcprivacy) records first-party Phase 1 data as linked to accounts for app functionality, with tracking off and no tracking domains. Other Data Types covers date of birth, Contacts covers referral relationships, and Other Usage Data covers practice actions. Check retention of search, IP-derived region and market activity with the production server. Revisit purposes if availability notifications become promotional.

No direct app-owned required-reason API use was identified. The accessed API array is empty. Bundled frameworks supply separate manifests, including Flutter’s file timestamp and system boot time reasons. Firebase startup and the real Pro store currently target Android only. Before iOS release, generate Xcode’s archive privacy report, verify every SDK, and reconcile the complete App Store answers with [Apple’s manifest guidance](https://developer.apple.com/documentation/bundleresources/describing-data-use-in-privacy-manifests), [required-reason API guidance](https://developer.apple.com/documentation/bundleresources/describing-use-of-required-reason-api) and [App Privacy definitions](https://developer.apple.com/app-store/app-privacy-details/).

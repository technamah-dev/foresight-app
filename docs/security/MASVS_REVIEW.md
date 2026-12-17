# Foresight security review · Sprint 7 I2

Reviewed 15 December 2026 on `sprint-7-hardening`, starting from `728cfa3`.
Scope covers [build prompt §9](../Foresight_Flutter_Build_Prompt.md#9-security-requirements-owasp-masvs-v2-aligned)
and the [Sprint 7 spec](../sprints/SPRINT7_SPEC.md). The headings follow the
[OWASP MASVS control groups](https://mas.owasp.org/MASVS/). This is a source and local
test review of the Flutter app. It provides no certification or production clearance.

**Release decision — keep production closed.** The highest priorities before accepting
real accounts are the server authentication and deletion controls, App Check enforcement,
production host and certificate policy, and device verification. Phase 2 stays disabled.
The sibling backend's `src/routes/stubs.ts` still returns 501 for auth, account, eligibility,
config, practice and engagement. The client tests use local fakes or fixtures for these.
No live accounts, purchases, partner systems or cloud settings were used.

**Reading the tables.** Implemented means the client has the control. Partial identifies
a remaining dependency or limitation. Pending identifies work outside this change. Paths
below are relative to the app repository, with Dart classes under `lib/`.

## Storage · MASVS-STORAGE

| Requirement | Status | Evidence and remaining work |
| --- | --- | --- |
| Protect access and refresh tokens | Implemented | `core/security/secure_storage_service.dart` uses `flutter_secure_storage`, the Android Keystore-backed defaults and iOS Keychain `first_unlock_this_device`. `SecureSessionService` restores tokens and expiry only. Before iOS release, resolve the reinstall policy in handover question 8. |
| Keep tokens, secrets and personal data out of ordinary persistence and telemetry | Implemented in app code | No app-owned preferences or disk DB for credentials or profiles. Account and eligibility caches are in memory. Analytics logs event names only in development. Review native SDK storage and telemetry on signed builds when providers are enabled. |
| Exclude backups | Implemented in app code | Android main manifest sets `allowBackup=false`. No app cache files are written for iCloud to back up. Recheck exclusions if persistent caching is introduced. |
| Wipe on logout and deletion | Partial | `AccountRepositoryImpl.deleteAccount` signs out on success. Sign-out and expiry clear credentials, privileges, cached repository data, disabled-lock preferences and app-held store identity and offers. `DeviceRegistration` requests FCM token deletion and waits before re-registering after a switch. Local storage and FCM failures are best effort. The BFF must revoke sessions, detach devices on logout/deletion and remove stale tokens per [Firebase guidance](https://firebase.google.com/docs/cloud-messaging/manage-tokens). Verify provider-side account cleanup before enabling the store. |

## Cryptography · MASVS-CRYPTO

| Requirement | Status | Evidence and remaining work |
| --- | --- | --- |
| Platform primitives and no embedded secrets | Implemented in app code | Secure storage uses the platform libraries. `CertificatePinner` extracts DER public key information and uses the `crypto` SHA-256 implementation. `IdempotencyKeys` uses UUID v4. Partner keys and signing stay off the device. Android Firebase client configuration and the public RevenueCat SDK key are distinct from server credentials. |

## Authentication · MASVS-AUTH

| Requirement | Status | Evidence and remaining work |
| --- | --- | --- |
| Short access lifetime, single-use refresh, revocation and logout-all | Partial | `AuthTokens` consumes `expiresIn`. `SecureSessionService` shares refreshes and stores replacement tokens. `AuthInterceptor` rejects stale responses and prevents requests from being retried under a different session. Profile offers both logout scopes. The server must issue short-lived access tokens (target 15 minutes), rotate refresh tokens once, detect reuse and revoke the chosen sessions. Local sign-out succeeds even when remote revocation fails. |
| OTP cooldown and throttling | Partial | `OtpViewModel` counts down the server's resend delay. The BFF must rate-limit both requests and verification attempts. The dev mock accepts any six-digit code. |
| Inactivity lock | Implemented | `DefaultAppLockService` uses `local_auth` with passcode fallback, cold-start locking and a configurable five-minute background timeout using wall and boot clocks. The user can disable it after verification. A failed availability query keeps the lock. A device confirmed to have no credentials follows the existing no-lock policy. The overlay excludes focus, touch and semantics. The service handles Back while locked. |
| Sensitive actions and fresh authentication | Partial | Account deletion reserves one action before confirmation and checks device credentials when available. Sprint 8 requires a fresh deletion code even when device credentials are unavailable. The local Fastify tests verify session binding, expiry, rollback and revocation. Production verification and external cleanup still need review. Contact changes and limit increases are unavailable. Require step-up before enabling either. The Phase 2 order stub requires successful authentication and checks the gate again afterwards. |

## Network · MASVS-NETWORK

| Requirement | Status | Evidence and remaining work |
| --- | --- | --- |
| HTTPS, WSS and TLS 1.2 or later | Implemented in app code | `Env` supplies HTTPS/WSS. `DioFactory` checks the API origin before credentials and disables HTTP redirects. The shared socket factory checks HTTPS and the configured BFF origin, including upgrades. The pinned Dart SDK's `SecurityContext` defaults to TLS 1.2 minimum. Android uses `usesCleartextTraffic=false` and [network security configuration](https://developer.android.com/privacy-and-security/security-config) in `res/xml/network_security_config.xml`. Runner has no ATS exceptions. |
| Primary and backup pins for API and WebSocket | Pending S7-3 | Both transports use `CertificatePinner.createHttpClient`. Local TLS fixtures cover primary, backup and rejection before request data. Staging and prod currently have **empty pin sets**. Normal certificate and hostname validation remain on. The Cloud Run leaf rotates outside our control. Do not ship a snapshot of that key. |
| App Check on HTTP and socket upgrades | Partial | `AppCheckInterceptor` covers both Dio chains, including refresh and logout. `WebSocketRealtimeService` checks the upgrade. Non-mock releases refuse to send without a token. Debug/profile permit a missing token for development. Android release uses Play Integrity. Verify [custom backend enforcement](https://firebase.google.com/docs/app-check/flutter/custom-resource) on both transports after console registration. The staging configuration uses monitor mode. Firebase and App Attest on iOS remain postponed. |

**Rotation plan.** After S7-3, verify how the chosen trust anchors or controlled keys
rotate. The existing implementation checks leaf keys only. An intermediate policy needs
chain-aware validation and its own tests. Ship the active and independent backup together
before changing the server, verify both transports and fallback on signed builds, then wait
for supported clients to adopt the new set. Retire the old key only after that overlap and
ship a replacement backup. Test mismatch, normal CA validation and rollback before rollout.

## Platform · MASVS-PLATFORM

| Requirement | Status | Evidence and remaining work |
| --- | --- | --- |
| Protect screens and app switcher | Implemented in app code | `AppPages`, `ScreenProtectionMiddleware`, `ScreenProtected` and `MainActivity.kt` apply Android FLAG_SECURE to the trade sheet, profile, account deletion, verification, deposit, withdrawal and real-money order. `PrivacyCover` covers the navigator on iOS while inactive, hidden or paused. Verify captures and transitions on devices. |
| Verified links, validated parameters and confirmation | Implemented for current scope | No public link routes, custom schemes or Universal Links. The Android launcher disables Flutter deep linking. Bindings validate tickers with `Validators.isMarketTicker`. Push opens a market only after sign-in and onboarding. Trades and deletion require in-app confirmation. Add verified domain associations before introducing external links. |
| Minimal push payloads | Partial | `alertTicker` reads only alert type and a validated ticker. `PushOpener` fetches details through normal navigation. S5-1 must limit both visible notification text and data on the sender, including lock-screen previews. |
| Web content | Implemented for current scope | No embedded WebView or partner web flow. Brief sources are displayed as text. Any future hosted verification flow needs Custom Tabs or SFSafariViewController. |
| Sensitive input | Implemented | Sign-up, OTP, profile name, referral code, alert price and trade amount disable suggestions, autocorrect and keyboard learning. OTP disables interactive selection and keeps one-time-code autofill. Copy is intentional for the user's invite code. |
| Permissions and exported components | Implemented for current scope | Notifications are requested from alert setup. No location permission or location collection. Future eligibility checks need an explanation, consent and while-in-use access. The only app-owned exported activity is the Android launcher. The staging merged manifest also shows permission-protected Firebase, Amazon billing and AndroidX receivers. Recheck the final signed manifest. |

## Code quality · MASVS-CODE

| Requirement | Status | Evidence and remaining work |
| --- | --- | --- |
| Validate inputs on both sides | Partial | `Validators`, route bindings, `JsonReader`, typed models and remote data sources check sign-in inputs, identifiers, amounts, sides and order keys. BFF authorization, eligibility, validation and idempotency remain mandatory for each operation. |
| Exclude debug tooling and verbose logs | Implemented in app code | `DefaultAppStartup` omits the HTTP logger in release. GetX logging is off. `pubspec.yaml` restricts fixtures to dev. `bootstrap` checks flavour consistency. Only staging and prod are accepted by `tool/build_release.sh`. |
| Dependency monitoring | Implemented locally | `tool/check.sh` enforces the lockfile, runs OSV when installed and reports `dart pub outdated --no-transitive`. Weekly pub updates are configured in `.github/dependabot.yml`. The owner's local-only checks replace hosted CI. |
| Block obsolete builds | Implemented in client | Launch reads public config before Welcome or session routing. `AppConfig.requiresUpdate` compares numeric major, minor and patch against Flutter's build name. `ConfigRepositoryImpl` latches an update screen above every route for the run. A missing minimum or failed fetch preserves offline behaviour. Staging still needs a working config route. Enforce the version floor on the server as well. |

## Resilience · MASVS-RESILIENCE

| Requirement | Status | Evidence and remaining work |
| --- | --- | --- |
| Obfuscation, split symbols, R8 and symbol upload | Partial | `tool/build_release.sh` splits symbols under ignored `build/symbols/<flavour>` and enables Dart obfuscation. `android/app/build.gradle.kts` enables R8 and resource shrinking. Upload awaits the S7-1 crash provider decision. |
| Runtime detection | Pending owner configuration | `FreeRaspService` wires root/jailbreak, simulator, debugger, hooking, app integrity, unofficial store and other callbacks. **Monitoring is off** until telemetry approval, watcher email and signing hashes are supplied. Device tests are outstanding. |
| Respond to compromise | Partial | Root, debugger, hooks and integrity signals trigger one warning. Practice remains usable. `ProViewModel` blocks store access, purchases and restores. `RealMoneyGate` blocks Phase 2 actions. The reporter logs signal names only. No BFF reporting contract exists yet (handover questions 4–5). A missing detector gives no assurance of device integrity. |
| Server attestation | Partial | See Network. Test valid, absent, expired and invalid attestation with server enforcement enabled before release. |

## Privacy · MASVS-PRIVACY

| Requirement | Status | Evidence and remaining work |
| --- | --- | --- |
| Minimise data, pseudonymous analytics and opt-in | Implemented for current scope | `DebugAnalyticsService` sends nothing externally. No analytics ID, cross-app tracking or marketing SDK is configured. RevenueCat receives an opaque account ID when enabled. Require consent and review provider data before optional analytics, marketing, crash reporting or RASP telemetry. |
| Deletion, privacy link, manifest and Play disclosures | Partial | I5 added the Runner manifest, a [Play worksheet](../store/DATA_SAFETY.md) and policy links on Sign-up and Profile. The public policy and deletion URLs, support details and production erasure flow remain pending. The deletion API is still a stub outside dev. |
| Rights requests and applicable law | Pending | Owner and counsel must define support identity checks, export, retention and deletion procedures and assess DPDP, GDPR and CCPA applicability. No legal compliance determination is made here. |

## Logging and supply chain

| Requirement | Status | Evidence and remaining work |
| --- | --- | --- |
| No credentials, OTPs, contact, location or document data in logs | Implemented in app code | `RedactingLogger` filters levels and redacts values. Release retains warnings and errors only. HTTP logs omit bodies and headers, mask cursors, alert IDs and search terms. Plugin failures use types or known codes. No identity documents are collected. Check native SDK logs separately on release devices. |
| Secrets, signing and store services | Partial | `.gitignore` excludes environment files, signing keys, symbols and service accounts. Tracked app files contain Firebase client configuration. A targeted source check found no service-account or private-key markers in the shipped sources or assets. No history audit was performed. Release still uses the debug signing configuration. Keep keys outside the repo and complete Play App Signing and App Store Connect setup under S7-2. |
| Flavour separation and bundle IDs | Partial | Android has three Firebase projects. Android and iOS use `com.technamah.foresight` plus `.dev` and `.staging` suffixes as appropriate. Dev uses fixtures. Staging and prod still share the staging API and socket hosts. Separate production before release (handover question 12). |

## Verification

On 15 December 2026, `tool/check.sh` ended with `All checks passed.` Formatting and analysis
passed, all 2,025 tests passed, and Android dev and iOS simulator dev built. OSV reported
no issues in 91 locked packages. Measured line coverage was 99.37% overall and 100% for
view models and repository implementations. The dependency report listed five upgradable
direct packages. The Android build warns that freeRASP still applies the Kotlin Gradle
Plugin. Check compatibility before changing the pinned Flutter SDK. This review did
not upgrade dependencies.

The security regressions include the following.

- `test/app/app_test.dart` and `test/data/repositories/repositories_test.dart` cover version blocking, session changes and the warning overlay.
- `test/core/network/` and `test/data/realtime/` exercise local TLS, origin checks, stale sessions, log masking and missing attestation.
- `test/core/security/`, `test/core/services/` and `test/app/startup/push_notifications_test.dart` cover lock state, token cleanup, account switching and SDK errors using fakes.
- `test/modules/` covers deletion, Pro and the Phase 2 prompt. `test/flows/` exercises the mock journeys.

Before release, repeat the cases on signed devices with real providers and an enforcing
backend. Simulator compilation and fake gateways cannot verify those integrations.

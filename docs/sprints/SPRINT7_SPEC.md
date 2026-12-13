# Sprint 7 spec: hardening and store prep

Build prompt section 13 item 8: a security review against section 9, a performance pass and an
accessibility audit, the iOS privacy manifest and the Play Data safety notes, store metadata, and
release builds. Branch `sprint-7-hardening`, cut from `sprint-6-phase2-shells`. Tasks: list I in
`project_status.md`.

## 1. Files and packages

- **No new packages** without the owner's OK. Symbol upload needs `firebase_crashlytics` or Sentry
  (S7-1).
- Android: `android/app/build.gradle.kts` (R8 shrinking and resource shrinking in release),
  `android/app/proguard-rules.pro` (keep rules if R8 needs them).
- `tool/build_release.sh`: release builds with `--obfuscate --split-debug-info=build/symbols`.
  It signs nothing: Play App Signing and an upload key from the owner (S7-2).
- iOS: `ios/Runner/PrivacyInfo.xcprivacy`, added to the Runner target.
- `docs/security/MASVS_REVIEW.md`: section 9, item by item, with where the app meets it.
- `docs/store/DATA_SAFETY.md` (Play) and `docs/store/LISTING.md` (both stores): drafts, with
  `[TODO: ...]` where the owner or counsel decides.
- Tests: accessibility guidelines (tap targets, labels, contrast) on the main screens.

## 2. Work

- **Release builds:** R8 and resource shrinking in release; obfuscated builds with split debug
  info; the symbols stay out of git. Release logs carry warnings and errors only.
- **Security review:** walk section 9 (storage, crypto, auth, network, platform, code quality,
  resilience, privacy) and fix what is missing. Certificate pinning on Cloud Run needs a decision
  first (section 7 item 11 of `project_status.md`; S7-3).
- **Accessibility audit:** Flutter's tap target, labelled tap target and text contrast
  guidelines on the main screens, plus the 200% text checks already in the view tests.
- **Performance pass:** long lists build lazily, the chart repaints alone, nothing polls while
  the app is in the background.
- **Privacy:** the iOS privacy manifest (data collected, tracking: none, required-reason APIs), the
  Data safety answers, and the in-app privacy policy link (`[TODO: URL]` until the owner gives it).
- **Store metadata:** names, descriptions (practice points have no cash value; no real money),
  category, content rating notes and the screenshot list, as drafts.

## 3. Not in this sprint

Store submission, signing keys, the real privacy policy text, and anything that costs money.

## 4. Open questions

- **S7-1** The owner: Crashlytics (free, Firebase is already in) or Sentry for crash reports and
  symbol upload, and OK to add the package.
- **S7-2** The owner: the Play upload key and App Signing enrolment; the Apple team ID (iOS is
  postponed).
- **S7-3** The owner: pin the Google Trust Services intermediate for Cloud Run, or a custom domain
  with our own pins (`project_status.md` section 7 item 11).
- **S7-4** The owner and counsel: the privacy policy URL, the support email and the store
  listing copy.

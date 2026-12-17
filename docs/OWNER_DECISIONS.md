# Decisions needed for launch: recommendations

Drafted 17 December 2026. For each open question that blocks Phase 1 (project_status.md §7), this gives a recommendation and its cost. Reply with the item number and **yes**, **no** or your choice. Nothing here is decided until you say so.

- **Free** means within a free tier at our size. Free tiers change, so check the provider's current pricing before you approve.
- Legal items need counsel. These recommendations are not legal advice.

## A. Accounts, practice data and alerts (Q16, Q19 to Q21)

These decide whether sign-in and practice trading can be switched on in staging. Today those routes answer 501, because the backend has only test storage.

| # | Decision | Recommendation | Cost | Work after yes |
| --- | --- | --- | --- | --- |
| A1 | Sign-in method at launch | **Email codes only.** Add phone (SMS) later, once there are users. Social sign-in later too. | Email delivery has free tiers. SMS costs per message, so leave it out. | Pick an email provider (A2), then connect it to the backend's code sender. |
| A2 | Email provider for sign-in codes | A transactional email service with a free tier, sending from a technamah.com address. You choose the provider; it needs the domain's DNS records. | Free tier at launch volume | Owner: create the account and add the DNS records. Me: connect it and keep the key in Secret Manager. |
| A3 | Where accounts and the practice ledger live | **Firestore** in the staging GCP project, replacing the test-only SQLite. | Free tier (about 50k reads and 20k writes a day). A new GCP service, so you approve it. | One backend sprint: move the account, practice and engagement stores to Firestore, keeping the tested rules. Then open the routes on staging. |
| A4 | Alerts and push delivery | **Firebase Cloud Messaging** for push, plus one Cloud Scheduler job to check alerts. | FCM is free. Scheduler allows a few free jobs a month per billing account. | Part of the same sprint, or the next one. |
| A5 | Data retention | Keep accounts until the user deletes them. Delete practice history with the account. Keep sign-in logs 30 days. | None | Written into the privacy worksheet for counsel to confirm. |

## B. Name, IDs, signing and hosting (Q9, Q12)

| # | Decision | Recommendation | Cost | Work after yes |
| --- | --- | --- | --- | --- |
| B1 | Final app name | Keep **Foresight** only if a trademark search for your launch countries is clear. Otherwise pick a new name before the store listing. | A search can be free; a filing costs money | Owner or counsel: run the search. |
| B2 | Bundle IDs | Keep `com.technamah.foresight` (prod), `.staging` and `.dev`. They can't change after the first Play upload. | None | None; they're already set. |
| B3 | Release signing | **Play App Signing**, with an upload key that you create and keep (I'll give you the one command). Never commit it, and never paste it here. | None | Me: wire the release build to read the key from a local file kept out of git. |
| B4 | Production backend | A separate GCP project for prod with the same Cloud Run setup (0 to 2 instances, budget alert), created at launch, not before. | Cloud Run's free tier covers low traffic | Me: deploy script and app config, once you approve the project. |

## C. Legal text, ages and regions (Q13, Q18, Q6)

Counsel must write or approve all of these. I can't write legal text for you to rely on.

| # | Decision | Recommendation |
| --- | --- | --- |
| C1 | Terms, privacy policy, "How contracts work" and risk disclosure | Counsel drafts them. Host them on technamah.com as public HTTPS pages, then I swap the app's TODO placeholders for the final text and URLs. |
| C2 | Minimum age | **18+ everywhere**, and 21+ where a region requires it (counsel lists those regions). The app already checks age on the server. |
| C3 | Practice-mode regions at launch | Start with the regions counsel clears. **Leave out India** until counsel confirms that showing Kalshi prices with play money is fine there. |
| C4 | Store listing and data safety | Counsel and you review `docs/store/LISTING.md` and `docs/store/DATA_SAFETY.md`. |
| C5 | Kalshi data credit | Ask Kalshi or counsel whether the licence requires a credit line such as "Market data from Kalshi". It's a small app change either way. |

## D. Pro (Q17, Q22)

| # | Decision | Recommendation | Cost |
| --- | --- | --- | --- |
| D1 | Ship Pro at launch? | **No.** Launch free, practice only, and add Pro in a later release. That removes the RevenueCat setup, store products, prices, subscription terms and AI brief costs from the launch path. | None now |
| D2 | If Pro does ship | You set the prices (the placeholders are $9.99 a month and $79.99 a year). The AI brief would use the Claude API on the backend, which costs per brief, so set a monthly budget. | Store fees, API usage |

## E. Device security (Q4)

| # | Decision | Recommendation |
| --- | --- | --- |
| E1 | freeRASP | **Accept the free tier.** It sends threat reports to Talsec; the privacy policy must say so (counsel). Choose a watcher email you'll actually read. |
| E2 | Signing hashes for freeRASP | These come from the release keys (B3) and Play App Signing. Once those exist, I'll add them to the config. |

## Not something I can do for you

- **Submit the Kalshi data-only application.** Submitting binds TechNamah LLP to Kalshi's rulebook and agreements. It also needs facts only you have: the street address, beneficial owners, funding, mobile number and documents. The answers are drafted in `docs/partners/kalshi/data-only-application-draft.md`.
- **Create accounts or keys** (email provider, Kalshi API key, signing key). You create them and keep the secrets. I wire them in.

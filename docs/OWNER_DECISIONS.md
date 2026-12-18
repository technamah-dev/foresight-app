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
| A3 | Where accounts and the practice ledger live | **Approved 2026-12-18: Firestore**, replacing the test-only SQLite. | Free tier (about 50k reads and 20k writes a day). | Three backend sprints, keeping the tested rules: 26 accounts (merged), 27 practice (merged), 28 engagement (merged). The test-only SQLite store is kept for tests (decided 2026-12-18). The routes open on staging once A1, A2 and C1 are settled too. |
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
| C5 | Kalshi data credit | **Settled by the licence (§7b):** every screen showing Kalshi data must show "Powered by Kalshi Research". This goes in the app (F1). |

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

## F. Required by the Kalshi data licence (no decision needed, app and backend work)

Applied for on 18 December 2026; terms in context doc §8. These must be done before the app shows Kalshi data in production.

| # | Work | Why |
| --- | --- | --- |
| F1 | **Done in Sprint 23 (merged 2026-12-18).** Show **"Powered by Kalshi Research"** on every screen with Kalshi data (Home, Markets, market detail, trade sheet, position, watchlist), and label any delayed or historical data. | §7b attribution |
| F2 | **Done in Sprint 23 (merged and on staging 2026-12-18); production refuses to start without enforcement. App Check is enforced on staging since 2026-12-18 (backend #12).** Backend: switch App Check from monitor to **enforce** on the market endpoints, and add per-client rate limits. Release builds still need Play Integrity with the release key (question 9). | §3e and §7a: no open API, safeguards against bulk extraction |
| F3 | Terms of Service: bind users to the data restrictions (no copying, scraping or redistribution). | §3f (counsel writes it) |
| F4 | Keep records of how we access, store and use the data, for 5 years. **The written record is done (18 Dec 2026): [data-handling record](partners/kalshi/data-handling-record.md), kept up to date with each change. Decided 2026-12-18: request logs stay on the free 30 days; the record, git history and Cloud Run revision history are our records.** | §13 audits |
| F5 | Choose a Launch Date we can meet when Kalshi sends the Order Form. | §3h: displaying in production by that date is a commitment |
| F6 | **Done in Sprint 25 (18 Dec 2026).** Send only the top of the order book. The backend used to fetch 20 levels and pass them all to the app; it now never calls Kalshi's order book and sends only the best asks. | Level 1, Basic Display Tier |

## Not something I can do for you

- **Kalshi identity verification.** Done by the owner on 18 December 2026.

- **Create accounts or keys** (email provider, Kalshi API key, signing key). You create them and keep the secrets. I wire them in.

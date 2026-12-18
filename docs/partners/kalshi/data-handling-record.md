# Kalshi market data: how Foresight accesses, stores and uses it

**Confidential:** this record refers to the terms of the Kalshi Data License Agreement (§14). Share it only with counsel, the team and Kalshi.

| | |
| --- | --- |
| Licensee | TechNamah LLP |
| Licence | Kalshi Data License Agreement, display and internal use. Applied for on 18 Dec 2026 (reference `INST_1797563233314_k7t0ni9kl`): Display Data Usage, Basic Display Tier, Level 1, live and historical data |
| Why this record exists | §13: keep records of our access, storage and use of the data for 5 years, and for 24 months after the agreement ends. Kalshi may audit once a year with 90 days' notice |
| Written | 18 Dec 2026, from the code at app `main` d22a693 and backend `main` a1d09c1. Updated the same day for Sprint 25 (top of the book only: app `main` 92e6498, backend `main` fb21ccf, on staging), and for Sprints 27 and 28 (per-user records on Firestore, section 2: backend `main` 32efd43, not deployed) |
| Status of the data | **Foresight does not show licensed Kalshi data yet.** Staging reads Kalshi's public **demo** API (`external-api.demo.kalshi.co`), and production isn't deployed. This record describes how the code will handle the data once it does |

## How to keep this record

- Update it in the same pull request as any change to how Kalshi data is fetched, cached, stored, sent, shown or logged. Each sprint that touches `foresight-backend/src/kalshi`, `src/markets`, `src/realtime`, `src/practice`, `src/engagement`, `src/routes/markets.ts`, `src/routes/ws.ts`, or the app's market screens and repositories checks this file.
- The git history of this file and of both repositories is the dated change log. Don't rewrite history on `main`.
- Keep these with it for the same 5 years: the signed Order Form and agreement, Kalshi's emails, the Cloud Run revision history of each production deployment, and any logs kept under the decision in "Open items" below.

## 1. Where the data comes from

Only the backend (`foresight-backend`, Cloud Run, `us-central1`) talks to Kalshi. The app never calls Kalshi directly and holds no Kalshi key.

| Kalshi source | What we ask for | Used for |
| --- | --- | --- |
| `GET /events` (REST, with nested markets) | 200 events per page, by status | The market list |
| `GET /events/{event}` | One event, without its markets | Category and titles on market detail |
| `GET /markets/{ticker}` | One market | Market detail and its current prices, and the best Yes and No asks on the trade sheet |
| `GET /series/{series}/markets/{ticker}/candlesticks` | 1-minute, hourly or daily candles for 1D, 1W, 1M or all time | The "Price history" chart |
| WebSocket `ticker` channel | Best bid, best ask, last price, volume and open interest for markets someone has open | Live prices. **Off** (`REALTIME_ENABLED=false`) until a production key exists |

- We never call Kalshi's order book endpoint (`/markets/{ticker}/orderbook`). Our licence covers top-of-book data only, and the market record already holds the best bid and ask (Sprint 25). `KalshiClient` has no method for it.
- The REST endpoints are Kalshi's public market data and need no key, so REST requests are not signed. The WebSocket always needs a key. When it is turned on, the key ID and private key come from GCP Secret Manager only (`KALSHI_API_KEY_ID`, `KALSHI_PRIVATE_KEY_PEM`). They are never in the app, git or chat.
- Requests to Kalshi go through a token bucket, at most 10 a second by default (`KALSHI_MAX_RPS`, capped at 20), with backoff on 429 and 5xx.
- One shared WebSocket connection serves every user. It subscribes only to markets someone has open, at most 50 per user (`WS_MAX_SUBSCRIPTIONS`), and unsubscribes when the last one leaves.
- The backend only passes on markets in the product lines we applied for. Markets outside the category map are dropped (`mapCategory`, `isShowableMarket`).

## 2. What the backend stores

- **Market data: memory only, per Cloud Run instance.** No market list, market record, order book or candle goes to a database, disk, Cloud Storage or BigQuery.
- The cache (`src/lib/cache.ts`) holds at most 2,000 entries and evicts the oldest first. How long each kind of entry stays fresh:

| Data | Fresh for | Also served if Kalshi fails, for up to |
| --- | --- | --- |
| A list page | 10 s | 60 s more |
| A market | 5 s | 60 s more |
| An event | 5 min | 60 s more |
| A market's best asks, for the trade sheet | 2 s | 10 s more |
| Candles | 60 s | 60 s more |

- Everything in it goes when the instance stops. This is the "only as reasonably necessary for display" caching that §3b allows.

### Per-user records that include Kalshi values (Firestore, not in use yet)

Sprints 27 and 28 (18 Dec 2026) added a Firestore store for the signed-in features. Those routes are closed on staging (501), and the Firestore database doesn't exist yet, so nothing is stored today. Once they open, these records keep a few Kalshi-derived values per user:

| Record | Kalshi-derived value kept | Why |
| --- | --- | --- |
| Practice journal (`ledgers/{user}/journal`) | The price of each practice buy or sell, taken from the best ask at that moment | The user's own practice history |
| Practice holdings (`holdings`) | The points paid (contracts times that price) and, once settled, the market's result | The portfolio and the friends forecast score |
| Saved practice responses (`ledgers/{user}/intents`) | The response to each order, including its price, so a retried request isn't charged twice | Idempotency |
| Market results (`resolutions/{ticker}`) | Yes or No, once per settled market | Paying out practice holdings once |
| Alerts (`alerts`) | The last Yes price an alert saw, to detect a move or a threshold crossing | Price alerts the user set |
| Event positions (`offsets/{ticker}`) | Only a sequence number, no price | Applying each market event once |

- No market list, rules text, candles or order book is kept, and the records hold no more than one price per trade or alert.
- Users see only their own records. Nothing in them is exported, and there is no bulk route (section 3).
- They are deleted with the account (A5), or when the user removes an alert.
- Whether keeping these per-user values is within the display licence is open item 6.

## 3. What the backend sends to the app

| Route | Sends |
| --- | --- |
| `GET /v1/markets` | At most 100 markets a page (50 by default): titles, category, status, times, best bid and ask, last price, volume, open interest |
| `GET /v1/markets/{ticker}` | One market, with its rules and settlement sources |
| `GET /v1/markets/{ticker}/orderbook` | Exactly three fields: the ticker and the best Yes and No asks. No bid levels, depth or quantities (Sprint 25) |
| `GET /v1/markets/{ticker}/candles` | Closing price, best bid, best ask, volume and open interest per candle |
| `/v1/ws` | Live updates for the markets the app subscribes to. Answers "not enabled" while realtime is off |

- Every response has `Cache-Control: no-store`, so no proxy or browser keeps a copy.
- There is no export, bulk-download or feed endpoint, and none may be added (§3e, §7a).

## 4. What the app stores and shows

- **Memory only, never saved between launches.** The app keeps a list page for 30 s, a market for 15 s and candles for 60 s (`market_repository_impl.dart`). It writes no market data to disk; secure storage holds only sign-in tokens and settings.
- Screens that show Kalshi data, each with the **"Powered by Kalshi Research"** credit (§7b, Sprint 23): Home, Markets (at the top of the list), market detail, trade sheet, order result, position, portfolio, Saved and Inbox in the library, and the AI brief.
- The chart is labelled **"Price history"**, so historical data is marked as such.
- The trade sheet shows only the best ask on each side. The app has no model for order book depth.
- The development build uses invented data marked "[Sample]" (`assets/mocks`). No Kalshi data is copied into the repository.

## 5. Safeguards against bulk extraction and open access (§3e, §7a)

- **Firebase App Check** on every API route: requests without a valid token from the real app are refused in enforce mode. Production refuses to start unless `APP_CHECK_MODE=enforce` (`src/config.ts`). Staging enforces it too, since 2026-12-18: only builds whose debug token is registered in the `foresight-tn-staging` Firebase project get through. Checked the same day: requests without a token, or with a fake one, got 403.
- **Rate limits per client:** 120 requests a minute overall, and 30 a minute for the market list, so paging through every market is slow. Checked on staging on 18 Dec 2026: the 31st list request in a minute got `429`.
- **Small pages:** at most 100 markets per list request.
- **Browsers refused:** CORS allows no web origins, and the app sends none.
- **Strict input:** tickers must match `^[A-Z0-9][A-Z0-9._-]{0,99}$`, and unknown query fields are rejected.

## 6. Uses we don't make

- No training or fine-tuning of AI or machine-learning models, and no text and data mining (§3d, §3e).
- No resale, redistribution, feed or API access for anyone else.
- No use for a competing real-money product.
- **The AI brief isn't built yet** (the backend answers 501). Its plan is to send market details to the Claude API to write a short brief. Before building it, confirm with Kalshi and counsel that this counts as display use and not as AI use or text and data mining under §3d and §3e.

## 7. Logs

- Cloud Run logs each request as structured JSON: method, route pattern, status code and request ID (`loggerOptions` in `src/server.ts`). Errors and Kalshi WebSocket events are logged too.
- They hold no market data, no IP addresses, no user agents, no query strings (so no search text) and no headers or tokens.
- They go to Cloud Logging's `_Default` bucket, which keeps them for 30 days, free. The owner decided on 2026-12-18 not to pay for longer retention (open item 3), so this record and the git history are the long-term record.

## Open items

| # | Item | Who | Why |
| --- | --- | --- | --- |
| 1 | **Done in Sprint 25.** The backend used to fetch 20 order book levels and send them all, with quantities, to the app. It now never calls Kalshi's order book and sends only the best asks, taken from the market record | Developer | Level 1 licence: top-of-book data only |
| 2 | **Done 2026-12-18.** App Check is enforced on staging (backend #12). Release builds still need Play Integrity with the release key (question 9) | Developer; release key from the owner | §3e, §7a |
| 3 | **Decided 2026-12-18: no paid retention.** Request logs stay on Cloud Logging's free 30 days. For §13 we rely on this record (kept current with every change), the git history of both repositories, the Cloud Run revision history, and the agreement and Kalshi's emails | Owner | §13 |
| 4 | Terms of Service that bind users to the data restrictions | Counsel (F3) | §3f |
| 5 | Confirm the AI brief is allowed before it is built (section 6) | Owner and counsel, with Kalshi | §3d, §3e |
| 6 | Confirm, before the signed-in routes open, that keeping the per-user values in section 2 (the price of each practice trade, market results, an alert's last price) is allowed under the display licence | Owner and counsel, with Kalshi if needed | §3b |

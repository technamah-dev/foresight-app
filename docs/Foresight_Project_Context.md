# Foresight: Prediction Market App — Project Context

**Last updated:** 15 December 2026 (approved contrast changes in section 6). Kalshi correspondence and agreements are current to 13 December. Other sections are current to 10 December.
**Owner:** Ansh Ramani, TechNamah LLP (Surat, India) · ansh@technamah.com · +91 9925130479
**Stage:** research done, partner talks started, play-money build is next

> This file collects everything decided and learned while planning the app. Give it to any teammate or AI coding assistant before they start work. Pair it with `Foresight_Flutter_Build_Prompt.md` for the build itself.
>
> Nothing here is legal or financial advice. Have counsel confirm anything legal before you rely on it.

---

## 1. Summary

TechNamah LLP plans **Foresight** (working name, check the trademark before launch). It is a mobile app for **event contracts**, also called prediction markets. Users buy "Yes" or "No" on real-world events, and each contract pays $1 if the event happens and $0 if it doesn't.

The app focuses on **non-sports markets**: economy, crypto, culture and weather.

Real-money prediction markets are **banned in India** and **licensed by the CFTC in the US**. TechNamah will not hold a licence itself. The plan has two phases:

1. **Phase 1: free play-money app.** It shows live Kalshi market data under Kalshi's free **data-only licence**. Users trade with free practice points that can't be bought or cashed out.
2. **Phase 2: real-money trading.** This runs through Kalshi's **TSV (technology service vendor) route**, but only after Kalshi's compliance review, a lawyer's review of the TSV agreement and a decision on which legal entity signs it. **Alpaca** (broker infrastructure) is a parallel option.

---

## 2. Status (10 December 2026; the Kalshi rows updated 13 December)

| Item | Status |
| --- | --- |
| Email to Kalshi (institutional@kalshi.com) | Sent 9 Dec 2026, ~23:35 IST, from ansh@technamah.com |
| Kalshi reply (Yessica, Brokers & Institutions) | Received 10 Dec. Data licence is free, TSV route is open. See section 8 |
| Our reply to Kalshi | **Sent** 10 Dec 2026 by the team directly (based on the draft in section 9.3) |
| Kalshi's answers (Yessica) | Received 10 Dec. US entity preferred; each user has their own Kalshi account and passes Kalshi's identity checks; our fee is ours to collect; restricted jurisdictions follow Kalshi's member agreement. See section 8 |
| Our reply to Kalshi's answers | Drafted 13 Dec (section 9.5), **not sent** |
| Kalshi member agreement and Kal AI terms | Copies in `docs/partners/kalshi/` (received 13 Dec); key terms in section 8 |
| Email to Alpaca (sales@alpaca.markets) | Sent 9 Dec 2026, ~23:36 IST, from ansh@technamah.com |
| Alpaca reply (Brendan) | Received 10 Dec. Asks for timezone, first jurisdiction and timeline |
| Our reply to Alpaca | Two drafts (section 9.2), **not sent**, waiting on the jurisdiction decision |
| Crypto.com partner form | Drafted (section 9.4), **not submitted**, by choice |
| Kalshi data-only application | **Submitted 18 Dec 2026** as TechNamah LLP (reference `INST_1797563233314_k7t0ni9kl`), from ansh@technamah.com. Display Rights only; Basic Display Tier, Level 1, live and historical data. Kalshi reviews in 2–3 business days. Identity verification for the primary contact **completed 18 Dec 2026**; now waiting on Kalshi's review. Agreement terms in section 8 |
| Wireframes (26 screens + flow map) | Done (section 6) |
| Industry report | Done (section 5) |

Emails were sent from the Gmail account contact@technamah.com using the "send as" address ansh@technamah.com. The display name recipients see is "TechNamah LLP".

---

## 3. Legal and regulatory landscape

### India

- The **Promotion and Regulation of Online Gaming Act, 2025** bans online real-money games, whether skill or chance. Lawyers say Polymarket- and Kalshi-style platforms fall under it.
- **Probo**, India's largest opinion-trading app, stopped real-money operations on 22 August 2025 when the bill passed. Its FY24 revenue was ₹459 crore with ₹92 crore profit. The Enforcement Directorate had frozen ₹284.5 crore of its assets in July 2025.
- Foreign platforms can be blocked under **Section 69A of the IT Act**, and the IT ministry has warned these services are illegal.
- **Rules for us:**
  - No real-money product for users in India, ever.
  - Before Phase 2, ask Indian counsel whether an Indian LLP may act as the technology vendor for real-money trading by overseas users.

### United States

- Event contracts are regulated by the **CFTC**. These are the ways in, using KPMG's ballpark figures:

| Route | What you are | Timeline | Capital |
| --- | --- | --- | --- |
| Technology service provider (TSP/TSV) | App or tech layer on a licensed exchange | 1–3 months | No CFTC minimum |
| Introducing broker (IB) | Customer-facing broker that routes to an exchange | 60–90 days | $45K net capital, or none if guaranteed by an FCM |
| Futures commission merchant (FCM) | Holds customer funds | 6–12 months | ~$1M+ |
| Designated contract market (DCM) | Your own exchange | 12–24+ months | ~$5M+ |

- **State pushback:**
  - Kalshi is under court orders that stop its sports contracts in Nevada and Michigan.
  - A Maryland federal judge sided with the state.
  - Minnesota passed a ban that requires geo-blocking.
  - Whether federal law overrides state gambling law is still unsettled.
- Sports made up about 80% of Kalshi's volume and 39% of Polymarket's (Pew, May 2026). Sports also carry most of the legal risk, so **Foresight stays non-sports**.

### App stores

- **Google Play** (real-money apps):
  - The app must be free to download.
  - It must not use Play in-app billing for funds.
  - It must block minors and users in locations where it isn't allowed.
  - Apps with real-money prediction-market features had to enrol in Google's prediction-market pilot by 1 June 2026.
- **Apple:**
  - Guideline **5.3.4** (gambling) applies.
  - Apple rejected a Polymarket front-end app, and a free football prediction app with prizes.
  - Prediction content tied to real money can force a Gambling age rating.
- **Avoid sweepstakes or prize mechanics.** Courts have generally treated casino-style sweepstakes as illegal gambling, and Manifold ended its sweepstakes in March 2025.
- **Phase 1 rules:** no cash prizes, no purchasable points, no cash-out.

---

## 4. Partners and contacts

| Partner | What it is | How to engage | Contact | Notes |
| --- | --- | --- | --- | --- |
| **Kalshi** | CFTC exchange (DCM) and clearinghouse (DCO) | Data-only licence (free) for display; TSV/ISV agreement for real money | institutional@kalshi.com · [Data-only application](https://institutional.kalshi.com/application?type=data-only) · [TSV application](https://institutional.kalshi.com/application?type=isv) · [TSV agreement](https://institutional.kalshi.com/docs/kalshi-tsv-msa-exchange.pdf) · [API docs](https://docs.kalshi.com/) | No revenue share. The TSV may charge its own user fee. Builder grants have ended. The "Tell us about it" form on kalshi.com/builders is not an application |
| **Alpaca** | API brokerage; Alpaca Derivatives LLC is a registered FCM; offers Kalshi contracts through its Broker API, including outside the US where local regulators allow | Broker API partnership | sales@alpaca.markets (new partners) · customersuccess@alpaca.markets (existing) · [Prediction markets docs](https://docs.alpaca.markets/us/docs/prediction-markets) | Every Alpaca account can paper-trade event contracts, which helps prototyping |
| **Crypto.com (CDNA)** | DCM and DCO (formerly Nadex), rented to brands; also runs its own OG app | Widget, API, partner programme | [Partner form](https://crypto.com/en/prediction/partners) (no email listed) · [Widget builder](https://widgets.crypto.com) | Powers Fanatics and Truth Social; FanDuel is moving sports contracts to it |
| **Polymarket** | US exchange through QCEX (bought for $112M); Builder Program for apps that route orders | Builder Program | [Builder docs](https://docs.polymarket.com/builders/overview.md) | Apple rejected one Polymarket front-end app |

**Others from the research:**
- **Broker guarantors and infrastructure:** OG Broker (Foris DAX FCM), Kinetic Markets, Apex Fintech, DriveWealth.
- **White-label vendors:** Plaee, Matchbook B2B, Shift Markets, ProphetX, Leverate, Match-Trade, SOFTSWISS, Mrkts.com.
- **Data APIs:** Dome, Tatum, Jupiter.

---

## 5. Industry research (summary)

Full report: [Prediction Markets Industry Report 2023-2026](https://claude.ai/artifact/4uHvc9pseNAD1yNZUmEnxj)

- **Volume:** about $15.8B in 2024, about $63.5B in 2025, and $409.7B in 2026 up to mid-October. Kalshi and Polymarket handled 89% of 2026 volume.
- **Kalshi revenue:** ~$1.8M (2023), ~$24M (2024), $263.5M (2025). PitchBook estimates ~$3.7B gross for 2026. Valuation was $40B in October 2026.
- **Polymarket:** no fee revenue until 2026, then an estimated ~$842M gross. Valuation was $15B in April 2026, with talks above $20B.
- **Robinhood:** $433M from event contracts in the first nine months of 2026. It bought its own exchange (MIAXdx, ~$79M for 90%) to keep the whole fee.
- **Costs:**
  - Marketing is about a third of Kalshi's revenue.
  - DraftKings is spending $650–700M and FanDuel $250–300M on prediction markets in 2026.
  - Polymarket returned 55% of its first fees to traders as rewards.
- **Lesson:** buying users is the biggest cost, and licences are bought or rented, not built. A studio should rent a licence, pick a niche and sell B2B development services.

---

## 6. Product concept: Foresight

### Positioning

- **What it is:** a clean, trustworthy, beginner-friendly app for non-sports event contracts.
- **Categories:** Trending, Economy, Crypto, Culture, Weather.
- **Users:** adults only (18+, or 21+ where required).
- **Regions:**
  - **Practice mode:** decide per region with counsel and store policy.
  - **Real money:** only where the partner and the law allow. Never in India.

### Revenue model (updated after Kalshi's reply)

Kalshi pays TSVs **nothing**, so all income is ours to create:

1. **Our own per-trade fee**, added on top of Kalshi's exchange fee and always shown before the user confirms. It must not be set up in a way that works against Kalshi or its contracts.
2. **Foresight Pro subscription** for alerts, AI market briefs and screeners. The wireframe uses placeholder prices ($9.99 a month, $79.99 a year). Bill it through Apple and Google subscriptions; this is allowed because it isn't trading money.
3. **Practice mode** as the free funnel that builds the audience.
4. **Referrals**, with rewards that follow partner and CFTC marketing rules.
5. **B2B development services**: building apps and dashboards for other prediction-market brands.

> The TSV agreement **forbids redistributing, sublicensing or selling Kalshi data**. Don't plan paid data widgets or feeds built on Kalshi data.

### Wireframes

Design canvas: https://claude.ai/artifact/JPtCMcLHmTGGuCeFpdDaFB

- **Main board:** the five key screens (eligibility gate, home, market detail, trade sheet, portfolio) plus the revenue legend.
- **Flow board:** a 14-step application flow from download to payout, with the blocked-user branches.
- **21 more screens:** one per step. The primary buttons are linked, so the Welcome screen can be played as a prototype.

| # | Screen | Phase |
| --- | --- | --- |
| 01 | Welcome | 1 |
| 02 | Sign up (phone + email, Apple/Google sign-in) | 1 |
| 03 | Verify code (OTP) | 1 |
| 04 | Region not eligible: offers practice mode and "notify me" | 1 |
| 05 | Age and risk (how contracts work, date of birth, 18+, risk disclosure) | 1 |
| — | Eligibility gate (location check, KYC, consents) | 2 |
| 06 | Identity verification (KYC: ID, selfie, address) | 2* |
| 07 | Verified | 2* |
| 08 | Deposit (ACH or debit card, weekly limit shown) | 2* |
| 09 | Deposit done | 2* |
| — | Home / discover (featured market, trending, Pro banner) | 1 |
| 10 | Markets list (search, categories, Yes/No prices) | 1 |
| — | Market detail (probability chart, rules, resolution source, AI brief teaser, Buy Yes/No) | 1 |
| — | Trade sheet (amount, shares, max payout, max loss, fee) | 1 (points) / 2 (money) |
| 11 | Alerts (price moves, results, closing soon, limit check) | 1 |
| 12 | AI brief (Pro) | 1 |
| 13 | Withdraw | 2* |
| 14 | Order filled | 1 |
| 15 | Position (value, P/L, sell early or buy more) | 1 |
| 16 | Resolved payout | 1 |
| 17 | Activity (trades, payouts, transfers, statements) | 1 |
| — | Portfolio (value, open positions, forecast score, invite) | 1 |
| 18 | Pro paywall | 1 |
| 19 | Invite friends (code, friends leaderboard) | 1 |
| 20 | Profile and settings | 1 |
| 21 | Trading limits (deposit cap, max per trade, reminders, break, self-exclusion) | 1 (reminders) / 2 (all) |

\* Under the Kalshi TSV agreement, users trade as **Kalshi members** or through a Kalshi member broker. KYC, deposits and withdrawals may therefore run through Kalshi's own flows, not ours. Redesign these screens once Kalshi confirms how the integration works.

### App flow (14 steps)

1. Download.
2. Sign up.
3. Region check. Not eligible → practice mode.
4. Age and risk.
5. KYC. If it fails → retry or support.
6. Fund the account.
7. Home.
8. Market detail.
9. Trade sheet.
10. Order sent to the exchange.
11. Position open.
12. Event resolves.
13. Payout.
14. Withdraw, or trade again.

### Design tokens (December UI refresh)

| Token | Value |
| --- | --- |
| Ink (text and selected tabs) | `#0F172A` |
| Yes and primary action | `#1D4ED8` on `#E0E9FF` |
| No | `#C1400C` on `#FFEBDD` |
| Pro | `#5B21B6` on `#F1ECFF` / `#F6F2FF` |
| Muted text | `#55647C` / `#475569` |
| Borders | `#E2E8F0` / `#7987A2` |
| Surfaces | `#FFFFFF`, `#F4F6FC`, `#E9EEFA` |
| Warning / blocked | `#9A3412` on `#FFF1E8` |
| Font | Inter (400–800) |
| Radius | Cards 14, featured panels 22, buttons 12, pills 999 |
| Button height | 52–54; touch targets 44 minimum |
| Phone frame | 390 × 844 |

---

## 7. Technical plan

### Stack

| Part | Choice |
| --- | --- |
| Mobile app | Flutter, MVVM with GetX (see the build prompt) |
| Backend (backend-for-frontend) | Node.js (NestJS), PostgreSQL, Redis |
| Auth | Firebase Auth or Supabase (phone OTP, email, Apple, Google) |
| Push | Firebase Cloud Messaging and APNs |
| AI brief | Claude API on the backend, plus news and official data sources |
| Subscriptions | RevenueCat over StoreKit and Play Billing (Pro only) |
| Analytics and crashes | Mixpanel or Amplitude, plus Sentry or Crashlytics |
| Location | Device GPS plus server-side IP checks; GeoComply if a partner requires it |

### Kalshi API facts (checked on docs.kalshi.com, 10 Dec 2026)

- **REST, production:** `https://external-api.kalshi.com/trade-api/v2`. The older host `https://api.elections.kalshi.com/trade-api/v2` also works and serves all markets.
- **REST, demo:** `https://external-api.demo.kalshi.co/trade-api/v2`.
- **WebSocket, production:** `wss://external-api-ws.kalshi.com/trade-api/ws/v2`. **Demo:** `wss://external-api-ws.demo.kalshi.co/trade-api/ws/v2`.
- Demo keys work only on demo hosts, and production keys only on production hosts.
- **Public market data over REST needs no authentication.** Endpoints:
  - `GET /series/{ticker}`
  - `GET /markets?series_ticker=…&status=open`
  - `GET /events/{event_ticker}`
  - `GET /markets/{ticker}/orderbook`
  - Trades and candlesticks endpoints
- **Hierarchy and fields:**
  - Data is organised as Series → Events → Markets.
  - Prices use dollar fields (e.g. `yes_bid_dollars`), and quantities use `_fp` fields.
  - The orderbook returns **bids only**, for Yes and No, because the two sides mirror each other.
  - Results are paginated with a cursor.
- **The WebSocket always needs authentication**, even for public channels (`ticker`, `orderbook_delta`, `trade`).
  - Subscribe with `{"id":1,"cmd":"subscribe","params":{"channels":["ticker"],"market_tickers":[…]}}`.
- **Authentication** for private endpoints and the WebSocket:
  - Headers: `KALSHI-ACCESS-KEY` (key ID), `KALSHI-ACCESS-TIMESTAMP` (milliseconds) and `KALSHI-ACCESS-SIGNATURE`.
  - The signature is base64 of a signature over `timestamp + METHOD + path`, with the path signed without its query string.
  - Ed25519 keys are recommended; RSA-PSS SHA-256 is also supported.
- **Rate limits:**
  - Read and write use separate token budgets. Most requests cost 10 tokens.
  - The Basic tier allows 200 read and 100 write tokens a second.
  - Going over returns HTTP 429 with no Retry-After header, so back off exponentially.
- **Architecture consequences:**
  - The app **never** holds Kalshi keys.
  - Our backend holds them, caches market data, opens the Kalshi WebSocket and relays updates to the app.
  - Kalshi's builder rules also forbid sharing API keys or asking users for theirs.

---

## 8. Kalshi's replies and agreements

### Reply from Yessica, Brokers & Institutions at Kalshi (10 December 2026)

> For the play-money version in the interim, you can fill out https://institutional.kalshi.com/application?type=data-only. We currently do not charge for display data licensing.
>
> For the real-money app, check out https://institutional.kalshi.com/application?type=isv. It contains the materials we request and review, as well as the agreement (https://institutional.kalshi.com/docs/kalshi-tsv-msa-exchange.pdf). The TSV application covers data display rights as well. Eligibility is contingent on Compliance review of policies, procedures, and business model, as requested in the form. Non-US founders are generally not a blocker. The typical review process is 1-2 days on our end.
>
> Your questions surrounding KYC, geolocation, and customer funds responsibilities are described in the TSV agreement.
>
> Kalshi does not provide transaction-based compensation or rev share for TSVs, but TSVs are permitted to charge users an additional user-facing fee. Integration is currently free.
>
> Our API docs are at https://docs.kalshi.com/.

### Yessica's answers to our reply (10 December 2026)

Kalshi's answers to the three questions in our reply (section 9.3):

> 1. US entity is preferred
> 2. Yes, user-facing fee collection is your purview / responsibility if you choose to impose one.
> 3. Restricted jurisdictions are described in Kalshi's member agreements at https://kalshi.com/regulatory/agreement. Kalshi's KYC process will generally block users from restricted jurisdictions from onboarding.

What they mean for us:

- **Entity:** Kalshi prefers a US entity for the TSV agreement (section 10, open question 2).
- **Accounts and fees:** we read the "Yes" as confirming that each user opens their own Kalshi account and passes Kalshi's identity checks. If we charge a user fee, collecting it is our job, not Kalshi's. Our reply (section 9.5) restates both, so Kalshi can correct us.
- **Restricted jurisdictions:** Kalshi's member agreement lists them (India among them; see its key terms below), and Kalshi's KYC generally blocks those users at sign-up. We still block India ourselves.
- **Still open:** who checks a user's location at sign-up and when they trade; how users link their Kalshi account to our app and add funds; and whether TechNamah LLP can hold the data-only licence until a US entity exists. Our reply (section 9.5) asks all three.

### Key terms of the TSV agreement (draft; have counsel review it)

- **Users:** they trade as Kalshi members under Kalshi's rules, or through a Kalshi member FCM or IB.
- **Our role:** we must **not** act as a registered IB, FCM or commodity trading adviser. We are a technology provider only.
- **Fees:** we may charge our own user fee, with no cap. We must give notice of material changes where the law requires it, and can't structure the fee in a way that works against Kalshi. Kalshi charges its standard exchange fee and **pays us nothing**.
- **Data:** a limited, revocable licence to display market data and route orders. No redistribution, sublicensing, selling or material modification.
- **Marketing:**
  - Kalshi drafts a joint launch announcement for our approval.
  - We share Kalshi's posts and use its approved assets.
  - Neither side may imply that the other endorses a third-party product.
- **Gaps for us to cover:** the agreement doesn't cover KYC, AML, geolocation, age limits or country bans. These come from Kalshi's rules and our own compliance, so blocking India is our job.
- **Records:** keep accurate records for the term and at least one year after. Report material proceedings and outages. Carry customary insurance.
- **Term:** two years, then automatic one-year renewals.
  - Either side can end the deal for an uncured breach (30 business days to fix), regulatory reasons or insolvency.
  - Kalshi can also end it at any time with 90 days' notice, or immediately if we change owners.
- **Liability:** capped at $1M per party, with the usual exceptions. Delaware law applies, and disputes go to JAMS arbitration in Wilmington.
- **Sports:** Kalshi won't defend or indemnify us against claims about the legality of sports contracts. This is one more reason to stay non-sports.

### Kalshi Data License Agreement, display and internal use (the one we signed up to; have counsel review it)

A copy is in `docs/partners/kalshi/kalshi-data-license-display-internal.pdf` (downloaded 18 Dec 2026). The agreement's terms are **confidential** (§14): share them only with counsel and the team. What we applied for (the Order Form, Exhibit A): Display Data Usage only; product lines Economics, Financials, Companies, Crypto, Culture and Climate; live and historical data; Level 1; Basic Display Tier (top of book only); delivered through the Kalshi API; shown only in the Foresight mobile app.

- **Display tiers:** Basic is top-of-book data only. Enhanced adds depth of book. The app shows only the best price, so Basic fits. Product lines or tiers can be added by written notice (about 10 business days).
- **Fees (§8):** free for the first 6 months. After that Kalshi may charge a monthly fee with 30 days' notice; if no agreement is reached in 30 days, either side may end the agreement. Fees are paid in USD by wire, grossed up for any withholding tax, with 1.5% a month interest if late.
- **Term (§10, §11):** 12 months, then automatic 6-month renewals unless notice is given 15 days before. Either side may end it for an uncured breach (30 days, or 15 for payment). Kalshi may end it at once for legal reasons, or with 90 days' notice when it stops providing a type of data to everyone.
- **Launch Date (§3h):** we must start displaying the data in production by the Launch Date in the Order Form, and use good-faith efforts on a joint announcement by the Announcement Date.
- **Required attribution (§7b):** every screen that shows Kalshi data must clearly show **"Powered by Kalshi Research"** (or other wording Kalshi gives). Historical or delayed data must be labelled as such. Kalshi's name and marks follow kalshi.com/brandkit. No suggestion of endorsement beyond that credit.
- **Restrictions (§3d, §3e, §7a):** no machine-readable, bulk, API or feed access to the data, or anything that lets others build a substitute data service; safeguards against bulk download and systematic extraction; no reselling or redistribution; no use to train AI or machine-learning models; no text and data mining; no use for a competing real-money product or for a competitor; no "high risk" categories. Formatting, charts and contextual commentary are allowed.
- **Storage (§3b):** store and cache the data only as reasonably necessary for display. This answers project_status question 23: short-term caching is fine; no long-term archive on the device.
- **Users (§3f):** anyone given access must be bound by written terms at least as protective as these restrictions. Our Terms of Service must say so.
- **Records and audits (§13):** keep records of our access, storage and use for 5 years, and for 24 months after the agreement ends. Kalshi may audit once a year with 90 days' notice (more often if it suspects a breach).
- **Liability (§16, §17):** we indemnify Kalshi for claims from our use of the data. Each side's liability is capped at $5,000 in the first year, then at the fees paid in the last 12 months. The data comes "as is", and Kalshi is not liable for delays or errors.
- **Other:** we must hold reasonable business insurance (§15). No public statements about the partnership without mutual written approval (§9). Assignment, for example to a future US entity, needs Kalshi's written consent (§18g). Delaware law; disputes go to JAMS arbitration in Wilmington before three arbitrators, costs shared (§18).

### Kalshi Member Agreement (version of 1 October 2026; have counsel review it)

The agreement every Kalshi member accepts to trade on KalshiEX LLC, a CFTC designated contract market. Our TSV users accept it as Kalshi members, and submitting Kalshi's application binds TechNamah to it as well (see "Application forms" below). It brings in the KalshiEX Rulebook, the Kalshi Klear Rulebook and the Kalshi Klear Self-Clearing Member Agreement, and the Rulebook wins any conflict. Kalshi can amend it on notice (section VI, acknowledgement E), so check https://kalshi.com/regulatory/agreement for a newer version before relying on this summary.

Copy: `docs/partners/kalshi/kalshi-member-agreement-2026-10-01.pdf` (8 pages, SHA-256 starting `fba2210faf19`; the file's own title is "Kalshi - Member Agreement (SMS update) (10.1.26) (clean)").

- **Restricted jurisdictions (section VI):** no one domiciled in, organized in or located in these places may trade event contracts: Afghanistan, Algeria, Angola, Australia, Belarus, Belgium, Bolivia, Bulgaria, Burkina Faso, Cameroon, Canada, Central African Republic, Côte d'Ivoire, Cuba, Democratic Republic of the Congo, Ethiopia, France, Haiti, Hungary, India, Iran, Iraq, Ireland, Italy, Kenya, Laos, Lebanon, Libya, Mali, Monaco, Mozambique, Myanmar (Burma), Namibia, New Zealand, Nicaragua, Niger, North Korea, People's Republic of China, Poland, Portugal, Russia, Singapore, Somalia, South Sudan, Sudan, Switzerland, Syria, Taiwan, Thailand, Ukraine, United Arab Emirates, United Kingdom, Venezuela, Yemen and Zimbabwe (55 named), plus any country or territory under US country-wide, territory-wide or regional sanctions. The ban covers trading event contracts only, not membership or other access, and Kalshi can still admit or refuse anyone.
  - For us: real-money eligibility must block this whole list, not only India. "Located in" counts, so where the user is when they trade matters too; our 13 Dec reply asks who checks that (section 9.5).
- **Age (section VI):** an individual must be of the age of majority in their state of residence, which isn't 18 in every state.
- **Account use (section V.E; section VI, acknowledgement P):** no one who hasn't been identified to Kalshi may use a member's account, and members keep their account details, including the account number, confidential. How we act for users comes from the TSV agreement.
- **Identity checks (section VI, acknowledgements K and L; section XIX):** Kalshi can ask for more information and verify what members tell it, including with criminal background and credit checks, and it collects name, address and other identifying details under the USA PATRIOT Act.
- **Funding (section VI, acknowledgements F to J):** it covers ACH deposits. A deposit is final once credited, except as the Rulebook allows. For 90 days, ACH-funded money can only be withdrawn to the bank account it came from. A returned ACH debit can bring fees and account limits, and the member must make good any of that money already used for trading.
- **Fees (section V.A; section VI, acknowledgement O):** members pay the fees posted on Kalshi's website, Kalshi posts fee changes before they apply, and it takes fees from the account.
- **Member funds (section VII):** Kalshi may invest them as CFTC rules allow.
- **Market makers and affiliates (section VI, acknowledgements C, T and U):** market maker programs can give market makers fee discounts, rebates and tools other members don't get, and Kalshi's affiliate Kalshi Trading LLC is also a member.
- **Data (section XI):** Kalshi gets a perpetual, royalty-free licence to members' trade and order data, including for marketing.
- **Calls and texts (section XII, the "SMS update"):** Kalshi may call or text members, including for marketing; members can reply STOP to opt out.
- **Liability (sections IX and X):** members indemnify Kalshi against third-party claims arising from their use. Kalshi isn't liable for consequential damages or trading losses, and its total liability is capped at the lesser of the purchase price of the assets in the claim or the member's total deposits.
- **Other terms:** either side can end it with written notice; no assignment without Kalshi's consent; New York law, with disputes settled under the Rulebook, which requires arbitration.
- **Disclosures (S6-4):** its event-contract and electronic-trading risk disclosures (sections III and IV) are a starting point for counsel's real-money wording. We don't copy them ourselves.

### Kal AI Assistant Agreement and Risk Disclosure (last updated 5 December 2026)

Kalshi's terms for Kal, its own AI assistant for Kalshi Pro users, added on top of the member agreement. It isn't an agreement with TechNamah and doesn't cover our app, but it shows how Kalshi handles AI around trading, which matters for our AI brief and any later AI features.

Copy: `docs/partners/kalshi/kal-ai-assistant-agreement-2026-12-05.pdf` (8 pages, SHA-256 starting `4a0389434f4f`). It may not be final: the acceptance clause (13.1) still has a bracketed placeholder, "[CLICKING “I AGREE” AND ENABLING KAL]", it refers to a "Customer Agreement" it never defines, and the file was exported from Google Docs. Ask Kalshi before treating it as final.

- **What Kal does (section 1):** answers questions about Kalshi markets and the user's own account, and prepares orders ("Order Tickets") and scheduled or conditional actions ("Triggers") for event contracts and perpetual futures. It runs on models from OpenAI, Anthropic, Google, Meta and xAI.
- **No advice (section 2):** its answers are information only, never a recommendation, a prediction or a guarantee, and it is built to turn down requests for advice.
- **AI risks (section 3):** it can be wrong, give different answers to the same question, misread instructions or make things up, so the user must check every answer and every ticket.
- **Orders (section 5):** nothing reaches the exchange until the user taps Approve on the ticket; a chat message isn't approval. A ticket expires after 30 minutes and can't be approved if the account has changed. An approved Trigger runs every time its condition is met without asking again, and ends after a year unless an earlier end is set. Kal can't move money, act on another account, change account or security details, or skip approval.
- **Data (section 4):** Kal uses public market data, Kalshi's help pages, web search and the user's own account data, never other users' data or identity, bank or login details. Every prompt, answer and approval is kept for at least five years for regulators, and inputs are used to train Kal or its models; enabling Kal is consent to that.
- **Security (section 7):** it names prompt injection as a risk, and users must not try to jailbreak Kal or give it passwords, bank details or ID documents.
- **Prohibited (section 8):** market manipulation, insider trading, and getting around eligibility or location limits, including the member agreement's restricted jurisdictions.
- **Responsibility (section 9):** an executed order that matches the approved ticket is the user's, even if Kal misread them; a mismatch is reviewed under the Rulebook.
- **Other terms (sections 10 to 12):** Kalshi can suspend or change Kal at any time; New York law; arbitration under the Rulebook.
- **For us:** our AI brief should make the same "information only, not advice" point. If AI ever prepares real-money orders, follow the same pattern: a full order summary the user must confirm, no standing instructions, and records kept as regulators require.

### Application forms (data-only and TSV share the first step)

- **Basic information:**
  - Full legal name of the entity, and whether it's a disregarded entity.
  - The real place of business (no registered-agent or PO box address).
  - State and country of incorporation.
  - Account email.
  - Mobile number, used for two-factor login (no landline).
- **Documents:** up to five files proving the entity exists (e.g. the LLP incorporation certificate and LLP agreement), in English or with a certified translation.
- **Later tabs:** Business Purpose, Funding, Account Users and Compliance (beneficial owners, compliance acknowledgements).
- **Binding terms:** submitting binds the entity to Kalshi's rulebook, member agreement, privacy policy and trading prohibitions, and to Kalshi Klear's rulebook and member agreement. Read them first.
- **Scope:** the forms are not for FCM or IB applicants. Incomplete applications are not reviewed.

---

## 9. Outreach log and drafts

### 9.1 Emails sent on 9 December 2026

**To Kalshi (institutional@kalshi.com).** Subject: *ISV and data licence enquiry: TechNamah (non-sports prediction app)*

> Hi Kalshi Institutional team,
>
> I'm Ansh Ramani from TechNamah LLP, a product design and engineering studio (Flutter, React, Node.js) working with clients in the US, UAE, UK and Australia.
>
> We're planning a consumer mobile app for event contracts focused on non-sports markets: economics, crypto, weather and culture. Other people would trade through our app, so we understand this falls under your ISV route. Before that, we'd like to launch a free, play-money practice version that shows Kalshi market prices.
>
> Could you help with these questions?
>
> 1. ISV route: what the application requires, what due diligence involves, the typical timeline, and whether you accept companies with non-US founders. We plan to set up a US entity.
> 2. Data: does a free play-money app that displays Kalshi prices need a data licence, and what are the terms?
> 3. Under the ISV model, who handles KYC, geolocation and customer funds?
> 4. What fees or revenue share apply to ISV partners?
>
> We will not offer real-money trading to users in India or any other restricted region. Our wireframes and full app flow are ready, and we'd be glad to walk you through them on a short call.
>
> Thanks,
> Ansh Ramani
> TechNamah LLP | technamah.com | +91 9925130479

**To Alpaca (sales@alpaca.markets).** Subject: *Partnership enquiry: event contracts through Alpaca's Broker API*

> Hi Alpaca Sales team,
>
> I'm Ansh Ramani from TechNamah LLP, a product design and engineering studio based in India (Flutter, React, Node.js). We work with clients in the US, UAE, UK and Australia.
>
> We're building a consumer app for event contracts focused on non-sports markets. We saw that Alpaca now offers Kalshi event contracts through its brokerage infrastructure. Rather than hold a licence ourselves, we'd like to explore building on your Broker API.
>
> Could you help with these questions?
>
> 1. Can a company with non-US founders become a Broker API partner for event contracts, and which countries can our end users be in?
> 2. Does Alpaca handle KYC, custody and payouts for end users, and what would we handle as the partner?
> 3. What fees, minimums and revenue share apply to partners?
> 4. Can we prototype with paper trading on event contracts first, and what do we need before going live?
>
> We will not offer real-money trading to users in India or any other restricted region. Our wireframes and full app flow are ready to share on a short call.
>
> Thanks,
> Ansh Ramani
> TechNamah LLP | technamah.com | +91 9925130479

### 9.2 Alpaca's reply and our drafts (not sent)

**Brendan (Alpaca), 10 December 2026:**

> Thanks for reaching out to Alpaca. I'd love to have a chat about what you're building. Please provide short details on the following: your timezone so I can offer suitable meeting options; the country, region, or jurisdiction you plan to target first; your intended timeline for launching the solution.

**Draft A, "US first":** IST (UTC+5:30), available 8:30 PM–12:30 AM IST (10 AM–2 PM ET / 7–11 AM PT). First target is the United States, where Kalshi's contracts are CFTC-regulated, and we plan a US entity. Timeline: a paper-trading prototype in Q1 2027 and a real-money launch in Q2–Q3 2027, subject to approvals. No users in India.

**Draft B, "ask their guidance":** same timezone and timeline. First target is whichever market Alpaca can support soonest, and we ask which jurisdictions that includes today. The US follows once a US entity exists. No users in India.

> Decide the first jurisdiction, check the meeting window and dates against your real availability, then send.

### 9.3 Reply to Kalshi (sent 10 December 2026)

The team sent this reply directly, not from the planning chat. Below is the draft it was based on; the sent wording may differ, so check the Sent folder for the final version.

Subject: *Re: ISV and data licence enquiry: TechNamah (non-sports prediction app)*

> Hi Yessica,
>
> Thank you for the quick and clear reply. It's very helpful.
>
> We'll submit the data-only application this week so we can start building the play-money version. In parallel, we'll prepare our compliance materials for the TSV application.
>
> Three quick questions before we apply for the TSV route:
>
> 1. Can TechNamah LLP, our Indian entity, act as the TSV, or would you prefer that we contract through a US entity?
> 2. Under the TSV model, does each end user open their own Kalshi account, with Kalshi handling identity checks? And how is our user-facing fee collected?
> 3. Are there any countries or user groups we can't onboard through a TSV integration?
>
> Thanks again,
> Ansh Ramani
> TechNamah LLP | technamah.com | +91 9925130479

### 9.4 Crypto.com partner form (not submitted)

The message asks about Crypto.com's partner models (widget, API, introducing broker, white label), whether it accepts non-US founders, who handles KYC, location checks and customer funds, fees and revenue share, and what documents it provides for store review. It also offers TechNamah as a development partner.

### 9.5 Reply to Kalshi's answers (drafted 13 December 2026, not sent)

Drafted in the planning chat for the team to send as a reply in the same thread, from the same account as the earlier emails (section 2). It replaces an earlier 13 Dec draft that re-asked what Kalshi had already answered, so don't send that one. When this reply goes out, mark it sent in section 2.

Subject: *Re: ISV and data licence enquiry: TechNamah (non-sports prediction app)*

> Hi Yessica,
>
> Thank you, this is very helpful.
>
> 1. Entity: Understood. We plan to set up a US entity and apply for the TSV route through it. Until then, is it fine for TechNamah LLP to hold the data-only licence for the play-money version, and move it to the US entity later?
> 2. Accounts and fees: Thank you for confirming that each user opens their own Kalshi account and goes through Kalshi's identity checks, and that any user fee we charge is ours to collect.
> 3. Restricted jurisdictions: Thank you for the link. On our side, the app keeps real-money features switched off in restricted regions, including India, so those users never reach Kalshi's KYC. Your first email said the TSV agreement covers geolocation, and we want to be sure we've read it correctly: does Kalshi check a user's location when they sign up and when they trade, or should the TSV run its own checks?
>
> One more question: is there integration documentation for TSVs beyond docs.kalshi.com, for example on how a user links their Kalshi account to our app and adds funds? If it's shared once the TSV application is approved, that's fine; we'll plan around it.
>
> Thanks again,
> Ansh Ramani
> TechNamah LLP | technamah.com | +91 9925130479

---

## 10. Decisions and open questions

**Decided**
- Never offer real money in India.
- Start with play money on Kalshi data. Real money comes later through a licensed partner (Kalshi TSV first; Alpaca is the alternative).
- Focus on non-sports markets.
- Build in Flutter, using MVVM with GetX and a backend-for-frontend that holds every partner key.
- Get revenue from our own fee, Pro and B2B services. There is no partner revenue share.
- Apply for Kalshi's data-only licence as TechNamah LLP (decided 17 December 2026), for the play-money app. Draft answers are in `docs/partners/kalshi/data-only-application-draft.md`. The TSV route for real money still needs the entity decision below.

**Open**
1. First real-money jurisdiction: the US, or whichever market Alpaca or Kalshi supports first?
2. Which entity signs the TSV agreement for real money: TechNamah LLP (India) or a new US entity? Kalshi prefers a US entity (section 8). The data-only licence goes in as TechNamah LLP.
3. Indian counsel's view on running a real-money front end from an Indian LLP.
4. Pricing: our per-trade fee, and final Pro prices.
5. How Kalshi integrates TSV users in practice. Partly answered on 10 Dec (section 8): each user has their own Kalshi account and passes Kalshi's identity checks, and collecting our fee is our job. Account linking, deposits and location checks are asked in our reply (section 9.5).
6. Practice-mode availability by region, including India, given store and legal advice.
7. The final app name and a trademark check.

---

## 11. Next steps, in order

1. **Kalshi data-only application: submitted 18 Dec 2026** (section 2). Identity verification is done (18 Dec); wait for Kalshi's review. On approval, create a production API key and store it in GCP Secret Manager; never put it in the app or in git.
2. **Send the reply to Kalshi's answers** (9.5), and **the reply to Alpaca** (9.2) once the first jurisdiction is decided. The 10 Dec reply to Kalshi (9.3) already went out; don't send it again.
3. **Build Phase 1** with `Foresight_Flutter_Build_Prompt.md`, using the backend for Kalshi data and an in-house practice-points ledger.
4. **Prepare the TSV compliance package:**
   - Business model description.
   - KYC reliance and geolocation policy (block India).
   - Responsible-trading policy.
   - Complaints process.
   - Marketing compliance.
   - Privacy policy (India DPDP Act 2023, GDPR and CCPA as relevant).
   - Records retention.
   - Funding details.
5. **Legal review:** a US lawyer for the TSV agreement and Indian counsel for the gaming law. Then decide the entity.
6. **Apply for TSV**, integrate trading behind a feature flag, then submit for store review.
7. **In parallel,** pitch TechNamah's development services to prediction-market brands.

---

## 12. Sources

- Kalshi: [API docs](https://docs.kalshi.com/) · [API environments](https://docs.kalshi.com/getting_started/api_environments.md) · [API keys](https://docs.kalshi.com/getting_started/api_keys.md) · [Rate limits](https://docs.kalshi.com/getting_started/rate_limits.md) · [Market data quick start](https://docs.kalshi.com/getting_started/quick_start_market_data.md) · [WebSocket connection](https://docs.kalshi.com/websockets/websocket-connection.md) · [Builders page](https://kalshi.com/builders) · [TSV agreement](https://institutional.kalshi.com/docs/kalshi-tsv-msa-exchange.pdf)
- Alpaca: [FCM registration post](https://alpaca.markets/blog/alpaca-registers-as-futures-commission-merchant-with-the-cftc-and-nfa-to-advance-launch-of-prediction-markets/) · [Kalshi partnership](https://alpaca.markets/blog/alpaca-partners-with-kalshi-to-expand-prediction-market-access-through-its-global-brokerage-infrastructure/) · [Prediction markets docs](https://docs.alpaca.markets/us/docs/prediction-markets)
- Crypto.com: [Partners page](https://crypto.com/en/prediction/partners)
- Licence routes: [KPMG, prediction markets path to entry](https://kpmg.com/us/en/articles/2026/prediction-markets-path-entry.html)
- Polymarket US launch: [Casino.org](https://www.casino.org/news/polymarket-drops-waitlist-goes-live-in-us-for-select-users/) · [Yogonet](https://www.yogonet.com/international/news/2026/05/14/120500-polymarket-moves-forward-with-us-comeback-as-ios-rollout-begins)
- State fights: [Bloomberg Law](https://news.bloomberglaw.com/crypto/cftc-fights-setbacks-in-quest-to-lock-down-prediction-markets)
- India: [Entrackr, Probo FY24](https://entrackr.com/fintrackr/probo-posts-rs-450-cr-revenue-and-rs-92-cr-profit-in-fy24-8692772) · [Indian Startup News, Probo shutdown](https://indianstartupnews.com/news/probo-shuts-down-real-money-gaming-business-ceo-says-everyone-advised-me-against-this-idea-9687756)
- Full industry report with all its sources: [Prediction Markets Industry Report 2023-2026](https://claude.ai/artifact/4uHvc9pseNAD1yNZUmEnxj)

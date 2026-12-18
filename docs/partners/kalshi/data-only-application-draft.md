# Kalshi data-only application: draft answers

Drafted 17 December 2026. **Submitted by the owner on 18 December 2026** (reference `INST_1797563233314_k7t0ni9kl`). The Business Model field allowed only 1,000 characters, so a shorter version of the business purpose was used. The Data Order went in as Basic Display Tier, Level 1, live and historical data. The agreement's key terms are in context doc §8.

- **[OWNER]** marks a fact only the owner can supply. Nothing there is guessed.
- **[CHECK]** marks something to confirm with counsel, or against the live form.
- The form's later tabs are known only by name (context doc §8, "Application forms"). Match each answer below to the field the live form actually asks for.

## Before you submit

1. **Counsel reads the binding terms.** Submitting binds the entity to Kalshi's rulebook, member agreement, privacy policy and trading prohibitions, and to Kalshi Klear's rulebook and member agreement. The member agreement and the Kal AI terms are in this folder. **[CHECK]**
2. **Entity: decided.** The owner decided on 17 December 2026 to apply as **TechNamah LLP**, for the play-money app only. Kalshi prefers a US entity (context doc §8), so the business purpose offers to move the licence to a US entity once one is formed. The question in the §9.5 reply is answered by applying, so that reply need not go first.
3. **Have the documents ready in English:** the LLP incorporation certificate and the LLP agreement (up to five files). Use a certified translation for anything not in English.
4. **Use a mobile number for two-factor login.** Landlines are not accepted.

## Step 1: Basic information

| Field | Answer |
| --- | --- |
| Full legal name of the entity | TechNamah LLP **[OWNER: exact name as on the incorporation certificate]** |
| Disregarded entity? | No **[CHECK: this is a US tax term; an Indian LLP is normally "No"]** |
| Principal place of business | **[OWNER: full street address in Surat, Gujarat, India. Not a registered-agent address or a PO box]** |
| State and country of incorporation | Gujarat, India **[OWNER: confirm it matches the certificate]** |
| Account email | ansh@technamah.com **[OWNER: confirm; it matches the address used with Kalshi so far]** |
| Mobile number (two-factor login) | **[OWNER: a mobile you control. +91 9925130479 is the number in our emails, if that is a mobile]** |
| Documents | LLP incorporation certificate; LLP agreement **[OWNER: attach]** |

## Business purpose

**Short description (for a one-line field):**

> A free, play-money mobile app that displays Kalshi market data for non-sports event contracts. No real money, no trading on Kalshi.

**Full description:**

> TechNamah LLP is a product design and engineering studio in Surat, India. We are building Foresight (working name), a mobile app for Android, with iOS to follow, that helps adults follow non-sports event contracts in Economy, Crypto, Culture and Weather.
>
> This application covers the first phase only: a free practice app. It displays Kalshi market data (market lists, prices, charts and order books), and users place practice trades with free points that have no cash value. Points cannot be bought, sold, transferred or cashed out, and there are no prizes. No orders are sent to Kalshi, and no user funds are handled.
>
> How we use the data:
> - Our backend fetches Kalshi market data, caches it and relays it to the app. The API keys stay on our backend; the app never holds them, and we never ask users for Kalshi credentials.
> - The data is shown inside our app only. We do not redistribute, resell or sublicense it, or offer it as a feed or widget.
> - Our backend filters out sports markets and sports combos, so the app never shows them.
>
> Real-money trading is a later, separate step. We plan to apply for the TSV route through a US entity, as you suggested, after counsel reviews the TSV agreement. We will never offer real money to users in India or any other restricted jurisdiction.
>
> If Kalshi would prefer a US entity to hold this data licence as well, please tell us. We are happy to move the licence to the US entity once it is formed.

**Likely follow-up fields:**

| Question | Answer |
| --- | --- |
| Product type | Mobile app (consumer). Display only, play money. |
| Website | technamah.com |
| Users and regions | Adults only (18+, or 21+ where required). Practice-mode regions are being decided with counsel and store policy (context doc §10, question 6). **[OWNER/CHECK: name the regions, or say "to be confirmed with counsel"]** |
| Launch timeline | **[OWNER: target date. The Phase 1 app is built and in review; it needs this licence, legal copy and a production backend before release]** |
| Expected users | **[OWNER: an honest estimate, or "pre-launch, no users yet"]** |
| Monetisation | No fees on practice trading. An optional Pro subscription (alerts, AI market briefs) through Apple and Google, priced separately from any trading. No paid data products. |
| Data needed | Public market data: series, events, markets, order books, trades and candlesticks over REST, and the ticker, order book and trade channels over the WebSocket for live prices. |

## Funding

| Question | Answer |
| --- | --- |
| How is the business funded? | **[OWNER: e.g. self-funded from TechNamah's service revenue. Give real figures only]** |
| Outside investors? | **[OWNER]** |
| Does the product handle customer funds? | No. Phase 1 is play money only; no deposits, withdrawals or payments for points. |

## Account users

| Question | Answer |
| --- | --- |
| Primary user | Ansh Ramani, ansh@technamah.com **[OWNER: title, e.g. Designated Partner]** |
| Other users | **[OWNER: anyone else who needs access, e.g. the engineer who creates the API keys]** |

## Compliance

| Question | Answer |
| --- | --- |
| Beneficial owners (usually 25%+) | **[OWNER: names, ownership %, and anything else the form asks, such as ID]** |
| Control person | **[OWNER: usually a designated partner]** |
| Registered with the CFTC, NFA or another regulator? | No. We are not an FCM, IB or CTA, and we don't intend to act as one. **[CHECK]** |
| Sanctions or legal proceedings | **[OWNER: answer truthfully. Counsel can help]** |
| Restricted jurisdictions | Real money is never offered in India or any other restricted jurisdiction. The app runs a region check at sign-up and keeps real-money features off. |
| Acknowledgements | Read every acknowledgement before ticking. Each one binds the entity. **[CHECK]** |

## Gaps to raise with counsel

- **Attribution.** The app does not currently say where its market data comes from (for example "Market data from Kalshi"). If the licence or Kalshi's brand rules require attribution, it's a small app change to add before release. **[CHECK]**
- **AI market briefs.** Pro's AI brief is built from market data. Confirm this is display, not "modification" or redistribution of Kalshi data. Also check it against the Kal AI terms in this folder. **[CHECK]**
- **Practice mode in India.** Showing Kalshi prices to Indian users with play money only is an open question (context doc §10, question 6). Confirm before naming India as a practice region. **[CHECK]**

## After approval

1. Create a **production** API key (Ed25519) in the Kalshi account. Demo keys do not work on production hosts.
2. Store the key ID and private key in GCP Secret Manager for the backend. Never put them in the app, in git or in chat.
3. Switch the backend's Kalshi settings to production and turn on live prices: `KALSHI_REST_BASE_URL`, `KALSHI_WS_URL`, `KALSHI_API_KEY_ID`, `KALSHI_PRIVATE_KEY_PEM` and `REALTIME_ENABLED=true`.
4. Mark the application as submitted, then approved, in context doc §2.

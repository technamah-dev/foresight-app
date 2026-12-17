# Sprint 6: Phase 2 shells

Sprint 6 builds the hidden real-money part of the app as non-working shells: the eligibility
gate, the identity check (KYC), deposit, withdraw, the real-money order and the Phase 2 limits.
Nothing here moves money, sends an order or collects identity data. Every screen sits behind
the `realMoneyTrading` flag, which `RealMoneyGuard` keeps off unless a build opts in (and always
in prod), and behind the server's eligibility, which India never passes. Branch
`sprint-6-phase2-shells`, cut from `sprint-5-engagement`; the PR targets `sprint-5-engagement`.

The owner asked on 2026-12-13 for the shells to be built before Kalshi's TSV details arrive
(build prompt §6: "screens and routes as non-functional shells behind the flag"). Every detail
that depends on Kalshi, counsel or the owner is a `[TODO: ...]`, and the questions are §8. The
screens are kept easy to replace: under the TSV agreement users trade as Kalshi members, so
identity checks and funding may run through Kalshi's own flows instead of ours.

## 1. Files and packages

No new packages. A location check for the gate would need one (`geolocator` or similar) and
the owner's OK, so it waits (S6-3); the gate uses the server's region check, as in Phase 1.

- `lib/data/models/real_money.dart`: `RealMoneyOrder` (ticker, side, contracts from 1 to
  10,000), with no price, amount or fee: those wait for Kalshi's order model (S6-2).
- `lib/data/repositories/real_money_repository.dart`: `RealMoneyRepository`, the Phase 2 seam:
  `startVerification`, `startDeposit`, `startWithdrawal` and `placeOrder` (with an idempotency
  key). Its shape is a placeholder until Kalshi says how a TSV acts for its users (S6-1, S6-2).
- `lib/data/repositories/impl/kalshi_tsv_real_money_repository.dart`: the only implementation,
  a stub. Every call is `Err(UnknownFailure())` and sends nothing, like Sprint 4's
  `KalshiTsvTradingRepository`, which stays as the seam for the shared trading reads.
- `lib/domain/real_money_gate.dart`: `RealMoneyGate`. `isOpen` is the flag and the server's
  eligibility; `canAct` also needs a device that is not compromised (build prompt §9: Phase 2
  blocks every real-money action on a compromised device).
- `lib/app/routes/`: `Routes.realMoney` (`/real-money`), `realMoneyVerify`
  (`/real-money/verify`), `realMoneyDeposit` (`/real-money/deposit`), `realMoneyWithdraw`
  (`/real-money/withdraw`) and `realMoneyOrder` (`/markets/:ticker/real-money`, with
  `realMoneyOrderOf`). Each runs `FeatureFlagMiddleware(Feature.realMoneyTrading)` first, then
  `AuthMiddleware`, `OnboardingMiddleware` and `EligibilityMiddleware`; verify, deposit,
  withdraw and the order add `ScreenProtectionMiddleware`. This closes the three
  `TODO(sprint-6)` notes in the middlewares and `app_pages.dart`.
- `lib/modules/real_money/` (build prompt §4): `eligibility_gate/` (the hub at `/real-money`),
  `kyc/`, `deposit/`, `withdraw/` and `order/`, each with a view model, view and binding. The
  bindings build the Kalshi stub themselves; Phase 1's data layer never registers it.
- `lib/modules/limits/`: a Phase 2 section, shown only when the gate is open.
- `lib/modules/profile/` and `lib/modules/market_detail/`: hidden entry points (§4).
- `lib/app/translations/en_us.dart`: the `real_money.*` keys and the new `limits.*` keys.

## 2. Backend status

The BFF has no real-money routes, and none are added: they wait for the TSV agreement and
Kalshi's integration details. The app needs only what exists: `/config`'s
`flags.realMoneyTrading` (false on staging) and `/eligibility/check`'s `realMoneyAllowed`.

## 3. Contract

No new endpoints. The gate reads `POST /eligibility/check` again when it opens; the region
check's rules are unchanged (Sprint 2 spec). `RealMoneyRepository` has no wire format yet.

## 4. Screens

All of them are hidden: a route opened while the gate is closed lands on not-found (flag off)
or Home (not eligible), and no entry point shows. Copy that depends on Kalshi or counsel reads
`[TODO: ...]`. No screen uses money words for points or shows a points balance.

- **Real money (the eligibility gate, `/real-money`):** reads the region check again. Eligible:
  what real-money trading through Kalshi is (`[TODO: Kalshi TSV description]`), the steps
  (verify identity, add funds, withdraw), links to Limits and support resources, and the
  real-money disclaimer (`[TODO: real-money disclosures]`). Not eligible: "not available in your
  region", never a VPN. A compromised device: the steps say real-money actions are blocked here.
- **Verify identity (`/real-money/verify`):** what Kalshi needs (`[TODO: ...]`) and Start
  verification. Screen protected.
- **Add funds (`/real-money/deposit`)** and **Withdraw (`/real-money/withdraw`):** the method
  and limits are `[TODO: ...]`; Continue. Screen protected. Deposit links to the deposit limit.
- **Real-money order (`/markets/:ticker/real-money`):** the market's title, Yes or No, a number
  of contracts, and a summary whose price, fee and total are `[TODO: ...]`. Place order asks
  for biometrics or the device passcode first (build prompt §9). Screen protected.
- **Every action** (start verification, continue, place order): blocked with a message on a
  compromised device; otherwise sent to the stub, which fails, so the screen says "Real-money
  trading isn't available yet." Nothing is collected or sent.
- **Limits:** with the gate open, a "Real-money limits" section lists the deposit limit, the
  maximum per trade, a break (cool-off) and self-exclusion as `[TODO: ...]` shells, and the
  support resources (`[TODO: counsel, e.g. 1-800-GAMBLER for US users]`). Raising a limit will
  need the step-up when it is real; nothing can be changed yet.
- **Entry points:** Profile's "Real-money account" and Market detail's "Trade with real money"
  show only when the gate is open.

## 5. Analytics

None: Phase 2 events wait for Phase 2.

## 6. Security

- Two locks before anything shows: the compile-time `RealMoneyGuard` (`--dart-define=
  FORESIGHT_REAL_MONEY=true`, never prod) and the server's flag; then the server's eligibility.
- The flag middleware runs first, so a hidden route looks like a route that does not exist,
  before the session is examined.
- Verify, deposit, withdraw and the order are screen protected (no screenshots, recordings or
  app-switcher previews).
- A compromised device blocks every action before the stub is called.
- The order needs the biometric step-up; a cancel or failure sends nothing.
- No partner keys in the app, no user broker keys asked for, no identity or payment data typed
  or stored, nothing logged about the user.

## 7. Tests

- `RealMoneyOrder` checks; the stub fails every call; the gate's four cases.
- Every Phase 2 route: flag off is not-found (even when eligible), signed out is Welcome, not
  onboarded is Age and risk, not eligible is Home, all open is the screen; the protected four
  turn screen protection on. The stand-ins in `app_pages_navigation_test` become the real
  routes, and the route table lists them.
- View models: each action on a compromised device, with the stub's failure, and (the order) a
  cancelled step-up; the gate's eligible, not eligible and failed region checks.
- Limits and the entry points: hidden with the gate closed, shown with it open.
- A flow test walks Profile → Real money → Verify identity, and Market detail → Trade with real
  money → Place order, with the flag on and the user eligible; with the flag off nothing shows.

## 8. Open questions

- **S6-1** Kalshi: how a TSV's users open their Kalshi account and pass the identity check
  (in our app through the API, in Kalshi's own flow, or through a member broker), and how our
  backend acts for a user (a consent step, or orders under our TSV credentials with the user's
  Kalshi account id). Users never paste their own API keys. Partly answered by Kalshi on
  2026-12-10: each user opens their own Kalshi account and passes Kalshi's identity checks.
  The reply drafted on 2026-12-13 for the owner to send asks for Kalshi's TSV integration docs
  on linking an account (`docs/Foresight_Project_Context.md` §8 and §9.5).
- **S6-2** Kalshi: deposits and withdrawals (in our app or only in Kalshi's flow; methods), the
  TSV API (endpoints beyond docs.kalshi.com, demo environment access for the backend), and the
  order model (prices, fees, totals). Kalshi says the TSV agreement covers customer funds; under
  it Kalshi charges its standard exchange fee, and our own fee is S6-5. The 2026-12-13 reply asks
  for the integration docs on adding funds.
- **S6-3** Kalshi and counsel: who enforces the allowed US states, location checks, the minimum
  age and responsible-trading limits (deposit limit, cool-off, self-exclusion); and whether the
  gate needs device location (a new package, the owner's OK). Partly answered: Kalshi
  (2026-12-10) points to its member agreement, which bars trading for anyone domiciled in or
  located in 55 countries, India among them, and sets the minimum age as the age of majority in
  the user's state (copy and key terms in `docs/Foresight_Project_Context.md` §8). Kalshi's KYC
  generally blocks restricted users at sign-up, and we still block India ourselves. The
  2026-12-13 reply asks who checks location at sign-up and when trading. Not asked yet: the
  limits.
- **S6-4** Kalshi and counsel: the disclosures required on real-money screens, and the support
  resources to list.
- **S6-5** The owner: our user fee (the TSV agreement allows one, with no cap), and whether
  TechNamah LLP or a US entity signs the TSV agreement. Kalshi (2026-12-10): a US entity is
  preferred, and collecting our fee is our job.

## 9. Not in this sprint

Anything that moves money or calls Kalshi; real identity checks, deposits, withdrawals or
orders; device location; the backend's real-money routes; real-money portfolio, positions and
activity (they reuse `TradingRepository` once Kalshi's model is known); Phase 2 analytics.

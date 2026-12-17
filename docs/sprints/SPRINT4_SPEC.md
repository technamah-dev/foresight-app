# Sprint 4: practice trading

Sprint 4 builds the practice trading loop: the trade sheet, the order result, the position (sell
early, buy more), the resolved payout, the portfolio with its forecast score, and the activity
list. Everything is in practice points, which have no cash value. Branch `sprint-4-trading`, cut
from `sprint-3-markets`; the PR targets `sprint-3-markets`.

## 1. Files and packages

No new packages: `uuid` (Sprint 1) makes the idempotency keys.

New:
- `lib/data/models/points.dart`: `Points`, an extension type over hundredths of a point, parsed
  from decimal strings such as `"10000.00"`. No doubles, like `Price`.
- `lib/data/models/orderbook.dart`: `Orderbook`, `OrderbookLevel`.
- `lib/data/models/practice.dart`: `OrderRequest`, `OrderFill`, `PracticePosition`
  (`PositionStatus` open, closed, settled), `ClosedPosition`, `ForecastScore`, `Portfolio`,
  `ActivityItem` (`ActivityType` buy, sell, payout, grant), `ActivityPage`.
- `lib/data/datasources/remote/practice_remote_data_source.dart`.
- `lib/data/repositories/trading_repository.dart`: the `TradingRepository` interface (build
  prompt §6), with `impl/practice_trading_repository.dart` (Phase 1) and
  `impl/kalshi_tsv_trading_repository.dart` (Phase 2 stub: every call returns
  `Err(UnknownFailure())` with a TODO; never registered in Phase 1).
- `lib/core/utils/idempotency.dart`: one UUID v4 per order intent (§4).
- `lib/modules/trade_sheet/`, `order_result/`, `position/`, `payout/`, `portfolio/`,
  `activity/`: binding, view model and view each.
- `lib/app/widgets/trade_summary.dart` (shares, max payout, max loss, fee: the same component
  Phase 2 will reuse), `points_text.dart`, `side_toggle.dart`.
- Tests mirroring each file, goldens for the trade summary, and `test/flows/trading_flow_test.dart`.

Changed:
- `markets_remote_data_source.dart`, `market_repository.dart` and its impl: `orderbook(ticker)`.
- `mock_routes.dart` and `mock_api_interceptor.dart`: `POST /practice/orders` answers with the
  request's ticker and side, so the app can check the fill matches the order.
  `GET /practice/positions/:ticker` answers the settled sample (`practice/position_settled.json`)
  for its market and the open sample, with the requested ticker, for any other.
- `assets/mocks/practice/*`: settled positions (`result`, `payout`) and activity types, with the
  contract test. `markets/detail/SAMPLE-GDP-26Q3.json` is the settled sample market (unlisted),
  so the dev app shows its title; the contract test checks that every practice ticker has a
  detail.
- `app_pages.dart`: the six routes become real; `analytics_service.dart`: the events in §5;
  `en_us.dart`; `README.md`.

## 2. Backend status

The staging BFF answers `/practice/*` (and `/auth/*`, `/me`) with stubs
(`../foresight-backend/src/routes/stubs.ts`). So Sprint 4 builds and tests the app against the
contract in §3 over the dev mock, as Sprints 1 to 3 did. Trading on staging needs the backend's
practice engine and real sign-in first (open question S4-1).

## 3. Contract

Points are decimal strings with two places; prices are decimal strings in `Price`'s format. The
server decides every fill, balance and settlement; the app shows what it returns and never
computes a balance itself.

- `GET /markets/{ticker}/orderbook` → `{ticker, yesBids: [{price, quantity}], noBids: [...],
  impliedYesAsk, impliedNoAsk}`. Kalshi returns bids only: implied Yes ask = 1 − best No bid,
  implied No ask = 1 − best Yes bid (build prompt §6). Either ask can be null (no bids).
- `POST /practice/orders`, header `Idempotency-Key: <UUID v4>`, body
  `{ticker, side: "yes"|"no", amount: "25.00"}`: the points to spend. The server buys as many
  whole contracts as the amount covers at the implied ask. 201 →
  `{orderId, status: "filled", ticker, side, contracts, averagePrice, cost, fee, maxPayout,
  maxLoss, filledAt}`. The same key returns the same fill. Errors (code in the error body):
  400 `invalid_order`, 409 `insufficient_balance`, 409 `market_closed`, 409 `no_liquidity`.
- `GET /practice/portfolio` → `{balance, unit: "practice_points", openPositionsValue,
  forecastScore: {brier, resolvedCount}, positions: [...]}`. Positions carry `ticker, side,
  contracts, averagePrice, cost, maxPayout, status, openedAt` and `status` open, closed or
  settled. Open ones add `currentPrice`, `marketValue` and `unrealizedPnl`; closed and settled
  ones add `realizedPnl` (from the server, so the app never computes it); settled ones also add
  `result` ("yes"|"no") and `payout`. Fields that don't apply are null. `unit` must be
  `practice_points`, or the app rejects the answer. `brier` is a decimal from 0 to 1, null (or
  ignored) while `resolvedCount` is 0.
- `GET /practice/positions/{ticker}` → one position (fields as in the portfolio); 404 when the
  user holds none.
- `POST /practice/positions/{ticker}/close`, header `Idempotency-Key` → `{ticker, side,
  contracts, exitPrice, proceeds, realizedPnl, fee, closedAt}`. Sprint 4 sells the whole
  position (S4-4).
- `GET /practice/activity?cursor=` → `{items: [{id, type, ticker, side, contracts, price,
  amount, occurredAt}], cursor}`; `type` is buy, sell, payout or grant (the starting points).
  `amount` is the signed change to the balance (negative for a buy); a grant's `ticker`, `side`,
  `contracts` and `price` are null.
- Realtime has no `position_update` yet: the screens refresh instead (§4).

## 4. Screens

All six are behind the signed-in and onboarded guards. The trade sheet keeps its screen
protection. Every screen works at 200% text, meets the tap target, label and contrast guidelines,
and shows the practice note: points have no cash value and cannot be bought, sold, transferred or
cashed out (build prompt §6).

- **Trade sheet** (`/markets/:ticker/trade`, the `MarketSide` as arguments):
  - The market title, a Yes/No toggle (preset from the arguments), the side's implied ask from
    the orderbook, and the balance from the portfolio.
  - An amount in whole points, with quick amounts (10, 50, 100, 500; S4-2).
  - The trade summary: shares = whole contracts the amount covers at the ask, max payout = shares
    × 1 point, max loss = the cost, and the fee line (0 in practice). It says these are estimates:
    the fill decides.
  - Confirm is enabled when the market is open, the ask exists, the amount buys at least one
    contract and fits the balance. One idempotency key per intent: a retry after a network
    failure reuses it; a changed amount or side, or a success, starts a new one.
  - Server errors show their message; `insufficient_balance` refreshes the balance. Success
    replaces the sheet with the order result.
  - The ask refreshes every 15 s while the sheet is open (orderbook, not ticks: the asks come
    from the bids).
- **Order result** (`/order-result`, the `OrderFill` as arguments): contracts, side, average
  price, cost, max payout, fee and time; "View position" and "Done" (back to the page the trade
  started from: the market, or the position after "Buy more"). "View position" goes back to the
  position when it is open below, else the position replaces the order result. Opened without a
  fill (a link), it goes to the portfolio.
- **Position** (`/positions/:ticker`): side, contracts, average and current price, value, P/L
  (up or down in words, not by colour alone), max payout, opened date. "Sell early" confirms
  with the server's current value (the position's `marketValue` as last read), closes the
  position and shows the realized P/L. One idempotency key per sale, as for orders; "Buy more"
  starts a new one. "Buy more" opens the trade sheet on the same side, and the position is read
  again when the sheet closes. No position → a message and a link to the market. A closed
  position shows its realized P/L and the link. A settled position shows the payout screen. It
  refreshes on open, on pull, and every 15 s while open.
- **Navigation**: two pages of one view model type on a stack share one view model (Sprint 3
  lesson), so a page that may already be open is reached with `NavigationService.backTo`
  (it goes back to it, using the `RouteStack` navigator observer) before it is opened anew.
- **Resolved payout** (`/payouts/:ticker`): the result, contracts, payout (in points), cost and
  realized P/L, whether the forecast was right in words. Reached from a settled position and the
  portfolio's Settled tab; a position that has not settled shows on the position page instead,
  and no position shows a message and a link to the market.
- **Portfolio** (`/portfolio`, a tab):
  - The balance with the practice note, the open positions' value, and the forecast score:
    the Brier score, lower is better, over N resolved forecasts. "—" until one resolves.
  - Open and Settled tabs, a link to Activity, pull to refresh, empty states that lead to
    Markets, and a refresh every 15 s while open.
  - Each position shows its market's title (read once per ticker through the market cache; the
    ticker until it arrives), side, shares, value and P/L, or for a settled one its result and
    realized P/L. Tapping it opens the position (a settled one, its payout), and the portfolio
    is read again on return. Positions sold early are in neither tab; Activity lists the sale.
- **Activity** (`/activity`): the paged history (buy, sell, payout, grant) by date, and a
  statements row that says statements come with real-money trading. Days follow the device's
  time zone; "Load more" at the end fetches the next page, and an item a later page repeats
  shows once.

## 5. Analytics

Plain strings only, no amounts or balances:
- `TradeSheetOpened(ticker, side)`.
- `PracticeOrderPlaced(ticker, side)`.
- `PositionClosed(ticker)`.
- `PortfolioViewed()`.

## 6. Security

- Tickers are validated before any request, as in Sprint 3.
- Idempotency keys are never logged: the redactor masks the header and every UUID.
- No real-money path: `KalshiTsvTradingRepository` is a stub, the `realMoneyTrading` flag stays
  off, and no copy uses money words for points.

## 7. Tests

- Models: strict parsing and points arithmetic.
- Repository and data source: idempotency headers, error codes, ticker checks.
- Mock routes: the fill echoes the order.
- View models with fake time: key reuse, refreshes, late answers dropped.
- Views in every state at 100% and 200% text, with the guidelines and a trade summary golden.
- Flow: Market detail → Buy Yes → trade sheet (a quick amount) → confirm → order result →
  position → sell early → portfolio (a settled position's payout) and activity
  (`test/flows/trading_flow_test.dart`, with the shared start in `test/helpers/flow_harness.dart`).

## 8. Open questions

- **S4-1** The backend's practice engine: where the ledger lives (Firestore's free tier is the
  likely choice, a new GCP service, so the owner decides) and real sign-in (OTP by SMS costs
  money). Until then, trading works in the dev flavour only.
- **S4-2** Quick amounts and the per-trade limits. For now: 10, 50, 100 and 500 points; at least
  one contract; at most the balance. Sprint 5's limits screen may add a cap.
- **S4-3** When the forecast score shows: now from the first resolved forecast.
- **S4-4** Partial sells. Sprint 4 sells the whole position.

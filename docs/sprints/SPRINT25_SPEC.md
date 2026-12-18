# Sprint 25 · Top of the book only

Writing the Kalshi data-handling record (18 Dec 2026) showed a gap. The backend
asked Kalshi for 20 order book levels and sent every bid level, with
quantities, to the app. Our licence is Basic Display Tier, Level 1, which
covers top-of-book data only. The app showed only the best asks, so this
changes no screen. The owner asked for the fix the same day (F6 in the
launch decisions).

Branches `sprint-25-top-of-book` in both repositories. The app branch is
stacked on `docs-kalshi-data-record` (PR #30). No new packages.

## B · Backend

- B1. Never call Kalshi's order book endpoint. Remove `KalshiClient.getOrderbook`
  and its types, so nothing can ask for depth.
- B2. `GET /v1/markets/{ticker}/orderbook` answers with exactly `ticker`,
  `impliedYesAsk` and `impliedNoAsk`. They come from Kalshi's market record
  (`yes_ask_dollars`, `no_ask_dollars`), which is top-of-book data, passed on
  unchanged. Kalshi's best ask on a side is 1 − the best bid on the other side,
  the same value the route computed before.
- B3. A side no one sells (missing, 0 or 1) has a null ask, as before.
- B4. The market is still checked before its prices are sent (404 otherwise).
  Kept fresh for 2 seconds in the cache, as the book was.
- Why not ask Kalshi for depth 1? Kalshi's docs couldn't be reached to confirm
  which level `depth=1` returns, and the demo books were too thin to test it.
  The market record needs no such assumption.

## A · App

- A1. `Orderbook` keeps only the ticker and the two asks; `OrderbookLevel` goes.
  Bid levels from an older server are ignored.
- A2. The development mocks send the same three fields.
- A3. The trade sheet is unchanged: it already used only the asks.

## Tests

- Backend: the route returns exactly the three keys, makes no Kalshi order
  book call, nulls a side no one sells, and stays 404 for markets we don't
  show.
- App: model, mocks, fixture contract and the mock trading flow on the new shape.

## Docs

- The data-handling record: open item 1 done, sections 1 and 3 updated.
- `OWNER_DECISIONS.md` F6 done; a note in the build prompt §6.

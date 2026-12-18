# Sprint 27 · The practice ledger on Firestore

The second of three sprints that move the backend from test-only SQLite to
Firestore (launch decision A3, approved 18 Dec 2026). Sprint 26 moved
accounts; this one moves practice points, holdings and settlement. The owner
asked for it on 18 Dec 2026.

Branch `sprint-27-firestore-practice` in both repositories. No new packages.
The app's code is unchanged.

## B · Backend

- B1. The practice rules (prices, costs, balance checks, liquidity, sale,
  settlement payout, views, forecast score, activity pages) move into
  `src/practice/rules.ts`, a module with no storage. Both stores use it, so
  there is one copy of the rules.
- B2. The routes call a `PracticeService`: portfolio, position, activity, buy,
  sell, settle. `SqlitePractice` wraps the existing engine (still needed by
  the engagement suites until Sprint 28); `FirestorePractice` is new.
- B3. Firestore layout:
  - `ledgers/{owner}`: the balance and the last journal sequence, so no request
    sums the journal;
  - `ledgers/{owner}/journal/{id}`: one entry per grant, buy, sell or payout;
  - `ledgers/{owner}/intents/{key}`: saved responses for idempotency keys;
  - `holdings/{owner}:{ticker}` and `resolutions/{ticker}`.
- B4. Each request is one transaction. It rechecks the session and account
  inside the transaction, grants the starting points once, then reads before
  it writes. The balance always equals the sum of the journal.
- B5. Settlement records the result, then pays open holdings 100 per
  transaction (a Firestore transaction allows 500 writes). Calling it again
  with the same result pays any batch an earlier call left unpaid; a
  different result is refused, as before.
- B6. Account deletion now also erases the practice data. A long journal can
  outgrow one transaction, so the deletion transaction leaves an `erasures`
  marker and the ledger and holdings are erased right after it commits. A
  marker that fails stays and is retried by the next deletion (or
  `erasePending()`, for a scheduled job later).
- B7. Staging is unchanged: the practice routes stay closed (501).

## Tests

- The practice suite runs on SQLite and on the Firestore emulator with the
  same expectations: one grant, fill and sale under competing servers and a
  restart, the balance under competing purchases, sub-cent costs, settlement
  once per holding, pagination, deletion erasing everything, bad requests,
  thin and expired quotes.
- New: a first activity request shows the grant; on Firestore, a request from
  an ended session is refused inside the store's own transaction.
- SQLite only: the forced-rollback test and the schema upgrade test, which
  depend on SQLite triggers and migrations.

# Sprint 9 · Local practice trading

## 1. Files and dependencies

Both repositories branch from sprint-8-auth-accounts. The backend extends
src/accounts/store.ts, src/lib/errors.ts and route registration, adds
src/practice and exercises it in test/practice.test.ts and test/loopback.ts.
Flutter uses the existing [practice client](../../lib/data/datasources/remote/practice_remote_data_source.dart)
and extends [the loopback test](../../tool/accounts_loopback_test.dart).
Use existing Node 24 temporary SQLite and synthetic quotes. No package changes,
paid services, partner calls or deployment. Practice points have no cash value.

## 2. Acceptance

- K0. Match [Sprint 4 §3](SPRINT4_SPEC.md) and the build prompt §6. Keep the normal service closed.
- K1. Migrate local storage. Bind the ledger to a verified, region-eligible adult with current consent. Grant the configured 10,000 points exactly once on first authorized use. Remove owner records on deletion.
- K2. Implement POST /practice/orders and POST /practice/positions/:ticker/close. Require a UUID v4 per intent. Commit the response, ledger entry and position together. Replay without repricing. Reject conflicting reuse.
- K3. Implement GET /practice/portfolio, GET /practice/positions/:ticker and GET /practice/activity. Return decimal strings, signed deltas, stable pagination and owner-scoped records.
- K4. Resolve each market once through a trusted internal operation. Award one point per correct contract and zero otherwise. Test both sides, early exits, repeat resolution and forecast scoring.
- K5. Exercise rollback, competing requests, restart, eligibility changes, isolation, error mapping and the existing Flutter models over loopback.
- K6. Run both local checks, record limitations and open stacked draft reviews.

## 3. Local assumptions for review

Synthetic top bids use ten-thousandths. Buy at one minus the opposite bid,
round total cost up to hundredths, and sell the whole position at its own bid,
rounding proceeds down. Use the zero fee in the existing practice fixtures.
Require a two-sided book to buy and enough quoted size for the full simulated fill. Each simulation reads
an independent snapshot and never consumes a real book. Reject missing,
expired or closed quotes for execution. An open holding with no usable mark
must not appear as a fabricated zero valuation.

The client addresses one position per ticker. Combine same-side purchases
using a contract-weighted price. Require closing before switching sides.
Reopening replaces the closed summary, preserving all activity. Score each
settled position once using the squared difference between the average entry
price for the chosen side and its binary outcome. Exclude early sales.

## 4. Release boundaries

Before external integration, review the assumptions above, market data permissions,
trusted quote freshness, official outcomes and corrections, limits, retention,
storage and the [Sprint 8 prerequisites](SPRINT8_SPEC.md#5-decisions-before-external-integration).
There is no real-money path, public resolution API, scheduled worker or live execution.

## 5. Reproducing the review

Check out both Sprint 9 branches with existing dependencies installed. Run
`tool/check.sh` in each repository and `flutter test tool/accounts_loopback_test.dart`
from the app. The email and phone journeys exercise the actual practice client
over HTTP with a local Fastify instance. The synthetic example starts at 10,000,
spends 42, sells for 43, spends 57 on the other side and settles for 100.
The final balance is 10,044 with one scored outcome. Duplicate requests and
repeated resolution leave that balance unchanged.

See [backend PR #2](https://github.com/technamah-dev/foresight-backend/pull/2)
for the schema, test harness and rollback notes. Temporary schema 2 is newer
than the Sprint 8 reader. Only disposable local databases may be recreated.

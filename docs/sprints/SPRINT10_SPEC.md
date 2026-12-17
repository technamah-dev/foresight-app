# Sprint 10 · Local engagement backend

## Files and boundaries

Stack both sprint-10-engagement branches on sprint-9-practice. Backend changes
cover src/engagement, src/routes/engagement.ts, route wiring, SQLite migration,
shared practice scoring, errors, test fixtures and tests. Flutter adds watchlist
endpoints, a remote data source and tests, and extends the existing loopback test.
Keep the existing app screens. No SDK, package, external provider or hosting changes.

## Acceptance

- L0. Follow [Sprint 5 §3](SPRINT5_SPEC.md) with server-side session, age, region and current consent checks. Only the isolated Sprint 8 test server mounts these routes.
- L1. GET /watchlist returns a private list of tickers under tickers. PUT and DELETE /watchlist/:ticker are idempotent and return 204. Watching alone never requests notifications.
- L2. GET and POST /alerts and DELETE /alerts/:id support three standard rules and two custom rules. Validate thresholds, ownership, duplicates and the injected test quota. Require a server entitlement for custom rules.
- L3. POST /devices binds a synthetic device to a session. Evaluate ordered synthetic events locally. Record minimal notification data for active devices in a local inbox. Remove mappings and pending entries on rotation, sign-out and deletion. No FCM traffic or token logging.
- L4. GET /referrals and POST /referrals/redeem use stable random codes. Reject unknown codes, self-referral and repeat redemption. No rewards.
- L5. GET /leaderboard/friends returns the account and direct referral neighbors only. Reuse Sprint 9 scoring, share ranks on ties and put unscored accounts last. Never return contacts, identifiers, balances or codes.
- L6. Exercise the API through Fastify and Flutter. Check database upgrades, restart, isolation, cleanup, replay and missing permissions. Run both full checks and open draft reviews.

## External decisions

S5-6 remains open for real alert rules, quotas and entitlements. Test inputs only
define synthetic scenarios. Before rollout, review durable storage, trusted feed
ordering and freshness, push permissions, secure token storage, content, delivery
and retries, retention, abuse controls, friend visibility and the Sprint 8 and 9
release conditions. No live push, billing, invitation sending or deployment.

## Reproduction

Use the sibling sprint-10-engagement checkouts and existing locked dependencies.
Run `tool/check.sh` in each repo. In the app also run
`flutter test tool/accounts_loopback_test.dart`. Each channel exercises
a watchlist, result notification, own-code refusal, second-account redemption,
leaderboard and deletion. The existing mobile screens are unchanged.
[Backend PR #3](https://github.com/technamah-dev/foresight-backend/pull/3)
includes the event harness and database migration. The normal server keeps
its existing stub responses. New test-only routes do not exist on that server.

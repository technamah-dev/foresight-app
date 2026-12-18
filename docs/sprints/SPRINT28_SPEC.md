# Sprint 28 · Engagement data on Firestore

The last of three sprints that move the backend from test-only SQLite to
Firestore (launch decision A3, approved 18 Dec 2026). Sprint 26 moved
accounts, Sprint 27 the practice ledger. This one moves watchlists, alerts,
notifications, devices and the push queue, Pro membership, invitations and
the friends leaderboard. The owner asked for it on 18 Dec 2026.

Branch `sprint-28-firestore-engagement` in both repositories. No new packages.
The app's code is unchanged.

## Approach (same as Sprint 27)

- Rules with no storage, shared by both stores: alert validation and
  firing (`price_move`, `price_above`/`below` crossings and rearming,
  `closing_soon`, `result`), retry timing (1 s, then 2 s, three attempts),
  invite code format and limits (3 replacements, 5 redemption attempts per
  minute), leaderboard ranking (competition ranking on the Brier score), the
  brief checks.
- An async `EngagementService` the routes call. `SqliteEngagement` wraps the
  existing SQL; `FirestoreEngagement`, `FirestoreNotifications` and
  `FirestoreMembership` are new. On Firestore the Pro and eligibility checks
  are async (`pro(owner)` reads the membership; `eligible(owner)` reads the
  account's current consent and region).

## Firestore layout

Per account, under `people/{owner}` (erased with the account):
- `people/{owner}`: an ordering counter (`seq`), the current invite code,
  `pushPaused`, `sharing`, the subscription (`version`, `product`, `expires`,
  `renewing`) and the invite limit windows;
- `people/{owner}/watches/{ticker}`, newest first;
- `people/{owner}/notices/{id}`, newest first, capped at 100.

Top level, because they are looked up across accounts:
- `alerts/{id}`: owner, ticker, type, threshold, baseline, fired;
- `devices/{id}`: owner, session family, keyed digest of the push token, platform;
- `inbox/{id}`: one queued push, with device, alert, owner, family, retry count
  and due time;
- `offsets/{ticker}`: last processed event sequence;
- `invites/{code}`: owner; `retiredInvites/{digest}`: replaced codes, never
  issued again;
- `joins/{guest}`: host (null once the host is gone);
- `storeEvents/{id}`: owner, payload.

## Lifecycle

- Ending a session (logout, logout-all, ending other sessions, deletion)
  removes its devices and their queued pushes, inside the same transaction.
- Account deletion's erasure (Sprint 27's `erasures` marker) also erases
  `people/{owner}` with its subcollections, the account's alerts, devices,
  queued pushes, invites, retired codes, store events and its own join, and
  clears `host` on joins it hosted.
- Every request that writes rechecks the session and account in its transaction.
- `evaluate` (one market event) and `drain` (deliver due pushes) each run in
  one transaction, as before; no network call inside a transaction.

## Tests

- The engagement suite runs on SQLite and the Firestore emulator with the same
  expectations. SQLite-only: forced rollbacks (triggers) and schema upgrades.
- Two new store-neutral tests: the newest 100 notices with their read state and
  membership across a restart, and refused redemptions counted per account
  across sessions.

## Not in this sprint

- Removing the SQLite store. It stays as the test reference for the rollback
  and upgrade tests and for the app's loopback test, which would otherwise
  need the emulator too. Retiring it is a separate decision for the owner.
- Staging stays closed (501).

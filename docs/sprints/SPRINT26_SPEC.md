# Sprint 26 · Accounts on Firestore

On 18 Dec 2026 the owner approved launch decision A3: keep accounts and the
practice ledger in Firestore instead of the backend's test-only SQLite. They
also approved the official `@google-cloud/firestore` package, splitting the
move into three sprints, and testing on the free local Firestore emulator
(with Java 21 installed for it).

- Sprint 26 (this one): accounts, sessions, sign-in codes and consents.
- Sprint 27: the practice ledger.
- Sprint 28: watchlists, alerts, notifications and friends.

Branch `sprint-26-firestore-accounts` in both repositories. The backend gains
one package, `@google-cloud/firestore` 9.4.1 (Apache-2.0). The app's code is
unchanged.

## B · Backend

- B1. One storage interface for accounts (`src/accounts/repo.ts`). Every
  method is one atomic step: open a sign-in code (with its throttles), mark it
  delivered or drop it, sign in, refresh or log out, identify a session, count
  or end other sessions, update the profile, record a consent, delete the
  account. The routes and the sign-in rules don't know which store they use.
- B2. The SQLite store keeps its tested SQL behind that interface. Practice and
  engagement still run on SQLite until Sprints 27 and 28, so their test suites
  use it.
- B3. The Firestore store (`src/accounts/firestore-repo.ts`) uses transactions
  for every step that reads then writes. Collections: `accounts`, `contacts`,
  `sessions`, `tokens`, `challenges`, `limits`. Document IDs are keyed
  digests: no email, phone number, code or token appears in an ID, and tokens
  and codes are stored only as digests, as before.
- B4. One account per contact, enforced by a `contacts/{digest}` document.
- B5. Account deletion removes the account, its contact entry, every session,
  refresh token and pending code in one transaction. Practice and engagement
  data join this in Sprints 27 and 28.
- B6. Short-lived documents (codes, throttles, sessions, refresh tokens) carry
  `expireAt`, so a Firestore TTL policy can delete them. Expiry is still
  checked on every request.
- B7. Nothing changes on staging. The default entry point keeps the account
  routes closed (501), as before.

## Why the routes stay closed

Opening sign-in on staging needs more than storage:

- a way to send sign-in codes (launch decisions A1 and A2: email provider and
  DNS records);
- the terms, privacy and risk texts the routes serve (C1, counsel);
- the practice ledger and engagement data on Firestore (Sprints 27 and 28).

When those are ready, the opening sprint creates the Firestore database,
grants the backend's service account access, and adds the TTL policies.

## Tests

- The account suite runs twice: on SQLite and on the Firestore emulator. Both
  must pass, with the same expectations, including two server instances
  sharing one store, concurrent sign-ins and refreshes, and deletion leaving
  nothing behind.
- The rollback test that makes deletion fail on purpose runs on SQLite only;
  Firestore transactions are all-or-nothing.
- `tool/check.sh` starts the emulator for the test step and fails if it can't.
  It needs firebase-tools and Java 21.

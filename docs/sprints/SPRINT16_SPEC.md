# Sprint 16 · Alert delivery retries

Files: Flutter push registration, startup tests and loopback tool. Backend
engagement schema and events, account migration, test fixtures, loopback,
engagement tests and ENGAGEMENT.md. No new packages or external services.
Stack on sprint-15-session-controls.

- R0. Continue item 21 using synthetic delivery outcomes only.
- R1. Persist per-message retries in temporary SQLite. Use at most three attempts, with provisional delays of one and two seconds. Keep in-app notices independent.
- R2. Recheck eligibility, session lifetime and Pro status on delivery. Stop on opt-out, token replacement, sign-out or deletion. Discard invalid device registrations and their queues.
- R3. Serialize overlapping registrations in Flutter, recheck the latest token and avoid stale writes after account changes.
- R4. Test restart, migration, bounded retries, cleanup, concurrent registration and both Flutter to Fastify journeys.
- R5. Record results, run full checks and open stacked draft reviews. Production scheduling, provider policy and rollout remain open.

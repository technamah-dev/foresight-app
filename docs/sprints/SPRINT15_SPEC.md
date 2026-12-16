# Sprint 15 · Other sessions

Files: Flutter account source and repository, data binding, Profile view and view
model, English translations, API paths, tests, loopback and store worksheet.
Backend account routes, account and engagement tests, ACCOUNTS.md.
No new packages or infrastructure. Stack on sprint-14-invite-controls.

- Q0. Extend the local account lifecycle from J4. No live sessions or deployment.
- Q1. Count other unexpired session families for the authenticated account. Return only a count. Never expose credentials, locations or device fingerprints.
- Q2. End all other sessions atomically while keeping the caller signed in. Invalidate refresh, deletion challenges, device bindings and pending pushes for the revoked sessions. Preserve account history and unrelated accounts.
- Q3. Let Profile request a fresh count, confirm sign-out, retry after failure and keep the existing local and all-device actions. Reset synthetic examples on account changes.
- Q4. Test cancellation, retries, expiry, isolation, restart, accessibility and both Flutter to Fastify journeys.
- Q5. Record checks and open stacked draft reviews. Production policy remains open.

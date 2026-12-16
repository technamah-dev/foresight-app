# Sprint 14 · Invite controls

Files: Flutter referral source, repository, dev sample, view model, view,
translations, network endpoints, tests, loopback and data safety notes. Backend
engagement schema, account migrations, friends service, routes and tests.
Use existing dependencies only. Stack both branches on sprint-13-leaderboard-privacy.

- P0. Continue referral abuse controls from item 21. Only synthetic local accounts.
- P1. Replace a code after confirmation, conditional on the current code. Invalidate the previous code atomically. Keep existing links, sharing choices and the one-redemption limit.
- P2. Exercise account-based throttling across sessions and restarts. Use provisional local limits only. Clear account state on deletion.
- P3. Confirm replacement, disable conflicting operations and reload on uncertain results. Dev samples reset on account change.
- P4. Verify stale requests, failed writes, expiry, isolation, accessibility and both Flutter to Fastify journeys.
- P5. Update project status and open stacked draft reviews after full checks. Production quotas, retention and rollout remain undecided.

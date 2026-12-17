# Sprint 13 · Friends leaderboard privacy

Files: Flutter referral model, source, repository, data binding, referral module,
English copy, dev sample, tests, loopback tool and data safety notes. Backend
account migrations, engagement schema, friends query, routes and tests.
No new packages. Stack both branches on sprint-12-notification-controls.

- O0. Take friend visibility from item 21. Use a provisional mutual opt-in for synthetic accounts. No deployment or provider calls.
- O1. New and migrated accounts start private. Store the preference per account and remove it on deletion. Require current onboarding gates for changes.
- O2. Only compare directly linked friends when both opt in. Filter before calculating ranks. Redeeming, turning off and turning on preserve referral limits and history.
- O3. Explain the audience and fields, provide a switch and refresh, and handle failed updates without claiming success. Keep dev choices session-specific.
- O4. Verify migration, restart, isolation, rank changes, opt-out, accessibility and Flutter to Fastify journeys.
- O5. Update the handover, run full checks and open draft reviews. Confirm production sharing policy separately.

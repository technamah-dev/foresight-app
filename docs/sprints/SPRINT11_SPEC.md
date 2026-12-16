# Sprint 11 · Saved markets, notifications and Pro

Stack both sprint-11-saved-pro branches on sprint-10-engagement. Flutter changes
cover the existing Home, Market detail and Alerts modules and bindings, the data
layer, translations, tests and loopback harness. Backend changes cover schema 4,
engagement history, subscription events, brief validation, routes and local tests.
No added dependencies, live billing, paid generation, deployment or provider traffic.

- M0. Preserve existing navigation, mock isolation and the Sprint 10 account gate.
- M1. Let users save or remove a market and open a private watchlist from Home. Saving never requests push access.
- M2. Record an account notification per alert event independently of push permission. Provide newest-first history, read state and navigation to the market. Keep alert management available.
- M3. Apply trusted synthetic store events internally. Handle activation, renewal, cancellation at expiry, immediate revocation, duplicate and stale events. Use one server entitlement for profile, custom alerts and briefs.
- M4. GET /ai-brief/:ticker serves only validated, current, sourced test content to eligible Pro accounts. Decline missing, unsafe or stale content. No client endpoint can mint subscriptions or publish a brief.
- M5. Test widget journeys, access controls, account isolation, migration, restart and Flutter to Fastify flows. Run local checks and create stacked draft reviews.

S5-2 and S5-3 remain open for provider accounts, products, terms, verified external
events, approved source rights, disclaimer, generation budget and cadence. This
sprint uses local substitutes for those external systems. No prices or legal copy
are approved here.

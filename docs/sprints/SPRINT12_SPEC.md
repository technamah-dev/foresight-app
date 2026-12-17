# Sprint 12 · Notification controls

Files: Flutter library view and Alerts view model, translations, library repository,
mock, notice model and remote source, network endpoints, tests and loopback tool.
Backend account migrations, engagement schema, routes, evaluator and tests.
Use existing packages only. Both branches target sprint-11-saved-pro.

- N0. Continue the open notification opt-out work in item 21 using synthetic sessions only.
- N1. Add an account-wide push pause. Suppress new push queue entries and remove pending deliveries atomically on pause. Keep in-app notices, rules and OS permissions independent. Resume only future deliveries.
- N2. Accept a bounded set of notification IDs for marking read. Keep later arrivals unread and enforce account isolation.
- N3. Expose pause, unread filtering, refresh, bulk read and clear empty states in the existing notification center. Preserve watchlist and individual market navigation.
- N4. Check session resets, restart, deletion, late arrivals, malformed requests and both Flutter loopback journeys. Review widget layout and accessibility.
- N5. Record results and open stacked draft reviews after both full checks pass.

This is a local integration slice. Real delivery policy, provider setup, costs and deployment remain open.

# Sprint 17 · Watchlist search and sorting

Files include the Flutter library view and page types, Alerts view model,
English translations, widget and flow tests, and project_status.md.
Stack the app on sprint-16-alert-retries. No new packages, backend changes,
analytics, storage or external services.

- S0. Use existing watchlist order and cached market titles. Keep queries local to the current route.
- S1. Match title or ticker without case sensitivity, including while titles arrive. Support newest, oldest and alphabetical order without mutating the saved list.
- S2. Show a search field, sort menu and reset action when no markets match. Preserve the existing empty watchlist and retry behavior.
- S3. Keep the search and sort when refreshing or returning from a market. Verify removal, reopening and isolation from the inbox.
- S4. Test normal and double text sizes, keyboard interaction and the main journey. Run the full app checks and open a stacked draft review.

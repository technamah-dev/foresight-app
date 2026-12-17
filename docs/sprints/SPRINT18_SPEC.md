# Sprint 18 · Offline banner and kept data

Build prompt §8 asks the app to "handle offline with a banner and cached data".
Sprint 3 kept loaded data on the market screens. This sprint adds the app-wide
banner and keeps loaded data on the remaining list screens.

Files: a new `core/network/connection_monitor.dart`, `DioApiClient`, app
services and both initial bindings, a new `modules/offline` view and view model,
`app.dart`, `StaleDataBanner`, the Activity, Alerts (rules, watchlist and inbox),
Referral and Market alerts view models and views, English translations, tests
and project_status.md. Stack the app on sprint-17-watchlist-search. No new
packages, backend changes, analytics, storage or external services.

- T0. Decide offline status from API outcomes only, with no connectivity
  package. A connection error or failed TLS handshake marks the backend
  unreachable. Any response, including an error status, marks it reachable.
  Timeouts and cancellations leave the status unchanged.
- T1. Show one banner above every route while the backend is unreachable. It
  sits under the app lock and privacy cover, never moves the route's state, and
  takes over the status bar inset. While it shows, the app checks `GET /config`
  every 15 seconds in the foreground. Try again checks at once. Screen readers
  hear it when it appears.
- T2. Keep loaded data when a refresh fails in Activity, the watchlist, the
  inbox, the alert rules, the friends leaderboard and Market alerts. Show an
  out-of-date notice with Try again. A failed first load still shows the error
  view. Read-backs after a failed write in Referral still replace the screen, so
  a privacy setting is never shown from old data.
- T3. Add pull to refresh to Activity, the alert rules, Referral and Market
  alerts. Refreshing Activity restarts paging from the first page.
- T4. Nothing is saved between launches. Storing Kalshi market data on the
  device waits for the owner, because the licence makes the data display-only.
- T5. Test the monitor, the banner at normal and double text size, each
  screen's refresh paths and the main journeys. Run the full app checks and
  open a stacked draft review.

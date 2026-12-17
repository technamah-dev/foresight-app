# Sprint 19 · Pause updates on covered screens

Build prompt §8 says realtime should "subscribe only while a screen is
visible". Until now a screen kept its live prices and refresh timers running
while another page covered it.

Files: `core/utils/foreground_timer.dart`, `data/realtime/live_prices.dart`, a
new `core/services/route_visibility.dart` and `app/widgets/cover_listener.dart`,
`app.dart`, the Home, Market detail, Portfolio, Position and Trade sheet view
models and views, tests and project_status.md. Stack the app on
sprint-18-offline-banner. No new packages, backend changes, analytics, storage
or external services.

- U0. A page counts as covered only when another page is pushed over it.
  Dialogs, bottom sheets and snackbars don't cover it. The app's navigator gets
  one `RouteObserver` for pages, and a `CoverListener` widget tells the screen's
  view model when it is covered and uncovered.
- U1. `ForegroundTimer` can pause. While paused it sends nothing. On resume it
  restarts with a full interval, and ticks once at once only if a full interval
  passed while paused, so a quick look at another page costs no request.
- U2. `LivePrices` drops its ticker subscriptions and stops polling while
  paused, so the socket unsubscribes. On resume it subscribes again and
  refreshes once, so prices are current straight away.
- U3. Home and Market detail pause their live prices. Portfolio, Position and
  the Trade sheet pause their refresh timers. A screen covered before its first
  load finishes starts paused.
- U4. Test the timer, live prices, the listener with pages, dialogs and back
  navigation, each screen's pause and resume, and the main journeys. Run the
  full app checks and open a stacked draft review.

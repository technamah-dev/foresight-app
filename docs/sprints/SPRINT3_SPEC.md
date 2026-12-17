# Sprint 3 spec: markets

Sprint 3 builds Home, the Markets list, Market detail with its probability chart, and the realtime
service with throttling (build prompt §13). The branch is `sprint-3-markets`, cut from
`sprint-2-onboarding`. Its PR targets `sprint-2-onboarding`.

The staging BFF (`technamah-dev/foresight-backend`) already serves market data. **Its responses
are the contract.** Where the Sprint 1 mock fixtures disagree with it, the fixtures change.

## 1. Packages

- `web_socket_channel: ^3.0.3` (brings in `web_socket` 1.0.1). It is needed for `IOWebSocketChannel`,
  which takes request headers and a custom `HttpClient`, so certificate pinning covers the socket.
- No chart package. The probability chart is a `CustomPainter`: one line, four ranges and a
  semantics summary, small enough to own. That is one less dependency to vet (build prompt §9,
  supply chain).

## 2. Decisions

- **Shapes from the BFF** (`src/markets/mapper.ts`). Every field the BFF marks nullable is
  nullable in the app.
  - `MarketSummary`: `ticker`, `eventTicker`, `seriesTicker`, `title`, `eventTitle`,
    `yesSubTitle`, `noSubTitle`, `category`, `status` (`upcoming`, `open`, `closed`, `settled`,
    `unknown`), `openTime`, `closeTime`, `expectedExpirationTime`, `yesBid`, `yesAsk`, `noBid`,
    `noAsk`, `lastPrice`, `previousPrice`, `volume`, `volume24h`, `openInterest`, `result`.
  - `MarketDetail` adds `eventSubtitle`, `rulesPrimary`, `rulesSecondary`, `settlementSources`
    (`[{name, url}]`), `canCloseEarly`, `latestExpirationTime` and `source`.
  - The list response is `{markets, nextCursor}`.
  - Candles are `{ticker, range, periodMinutes, candles: [{ts, priceClose, yesBidClose,
    yesAskClose, volume, openInterest}]}`, with `range` one of `1D`, `1W`, `1M`, `ALL`.
  - Unknown `status` values read as `unknown`, so a new server value never breaks parsing.
- **Exact prices.** Prices arrive as dollar strings such as `"0.41"` or `"0.4100"`. They are parsed
  exactly into `Price`, an extension type over an `int` of ten-thousandths (0.4100 → 4100) that
  must lie between 0 and 1. Prices are never doubles. Quantities (`volume`, `openInterest`, the
  BFF's `_fp` strings) parse exactly too.
- **Price display.** Prices are drawn as the wireframe shows them. One formatter,
  `Formatters.price`, formats every price, so the unit can change in one place. Until S3-1 is
  answered a price is a whole number with no unit: a pill reads "Yes 41" or "No 59", and "Yes –"
  when nobody offers that side. Phase 1 never shows a currency symbol. The "chance" figure is the
  last price as a percentage ("42%"). With no trade yet, it is the midpoint of the Yes bid and ask.
  Its change against `previousPrice` reads "▲ 3" or "▼ 3", and screen readers hear "Up 3
  percentage points"; under half a point shows nothing.
- **Market data repository.** `MarketRepository` provides `list(MarketQuery)` → `MarketPage`,
  `detail(ticker)` and `candles(ticker, CandleRange)`.
  - Caches: list pages 30 s (by query and cursor), detail 15 s, candles 60 s (by ticker and range).
    Each is a `KeyedTtlCache` of at most 32 keys; the least recently used key goes first.
  - Every cache is cleared on a session change. `refresh: true` skips the cache. Refreshing the
    first page of a query forgets all of that query's pages, since later pages may change too.
  - A ticker outside the BFF's pattern is never sent: the data source answers `NotFoundException`.
    An answer about another ticker or range is malformed.
  - Dio's default transformer already decodes large bodies off the main isolate (build prompt §8).
- **404 → `NotFoundFailure`.** It is a new `AppFailure` case with message key `failure.not_found`.
  Market detail shows it as "market not found", like an invalid ticker.
- **Home without a discovery endpoint.** The BFF has no curated list yet. Home loads the first page
  of `GET /markets?status=open`. The pure function `Discover.from(markets)` takes the market with
  the highest `volume24h` as featured, and the next five as trending (ties keep server order). When
  the BFF adds curation (open question S3-2), Home switches to it. The BFF's `status` already
  defaults to `open`, so the app does not send it. Only open markets are ranked.
- **Sort waits for the server.** The BFF pages through Kalshi events, so only the server can sort
  the whole catalogue, and it rejects unknown parameters with 400. The sort menu (most traded,
  closing soon) appears only when the server flag `marketSort` is on (default off). Only then does
  the app send `sort`.
- **Search and filter.**
  - Search is debounced by 300 ms, trimmed, and needs at least 2 characters (the BFF allows up to
    64).
  - Category chips: All, Economy, Crypto, Culture, Weather.
  - Paging is infinite scroll, driven by `nextCursor`, with pull to refresh.
  - The BFF filters one upstream page at a time, so a filtered page can be empty while
    `nextCursor` is set. The list then loads the next page by itself, up to 5 pages in a row,
    and after that shows a "Load more" row. "No results" shows only when there are no more pages.
  - A new query cancels the old one: a late response for an old query is dropped.
- **Navigation shell.** Home, Markets, Portfolio and Profile are top-level tabs on a shared
  `AppNavigationBar`. Switching tabs replaces the stack (`offAllNamed`), so there is no back stack
  between tabs. Market detail is pushed on top. Portfolio and Profile stay placeholders until
  Sprints 4 and 5. If the wireframe draws a different tab set, the wireframe wins. Home's
  category shortcuts open the Markets tab filtered: the category travels as the route's
  arguments, and a link can say `/markets?category=economy`.
- **GetX and repeated pages.** get 4.7.3 links a view model to its route by type only. When a
  route replaces a stack that still holds its own page, the old route's cleanup closes the new
  page's view model (its `delete()` reaches the new instance), and the new page stops loading. So
  `offAllNamed` never targets a page already in the stack: Not found's "Go to home" first goes
  back to the bottom page (`NavigationService.backToRoot`) and stays there when it is Home. For
  the same reason, a second Market detail must not be pushed on top of another one until the
  view models are tagged per route (relevant once alerts deep-link to markets, Sprint 5).
- **Realtime.** `RealtimeService.ticker(ticker)` returns a stream of `MarketTick`, and `status`
  reports `live`, `connecting` or `offline`.
  - One socket to `Env.wsUrl` (`/v1/ws`), using the BFF protocol:
    - Out: `{"op":"subscribe","tickers":[…]}` and `{"op":"unsubscribe","tickers":[…]}`.
    - In: `subscribed`, `unsubscribed`, `ticker` and `error` messages.
    - A `ticker` message carries `yesBid`, `yesAsk`, `lastPrice`, `volume`, `openInterest` and
      `ts`.
  - The upgrade request carries the access token and the App Check token as headers, never in the
    URL. It uses the pinned `HttpClient`.
  - Subscriptions are reference-counted: the first listener subscribes, and the last cancel
    unsubscribes. Every ticker is subscribed again after a reconnect. The BFF takes 1 to 20
    tickers per message and 50 subscriptions per socket, so frames are batched by 20, and screens
    keep few tickers live (Market detail one, Home six).
  - A token that expires within 60 s is refreshed before connecting. Signed out, there is no
    socket until the next sign-in; signing out or expiring closes it.
  - Reconnects use exponential backoff with full jitter, from 1 s up to a 30 s cap, and never
    less than 250 ms. The backoff resets after the first message on a new connection, and on
    sign-in and return to the foreground. Status is `live` from that first message.
  - The socket closes when the app goes to the background, and after 10 s with no subscriptions.
  - Messages over 4 KiB, malformed messages and messages for tickers not subscribed are dropped,
    and their content is never logged.
  - Throttle: at most 4 updates per second per market. The first update passes at once, and the
    latest update wins after that.
  - The BFF answers `/ws` with 503 `realtime_disabled` until Kalshi keys are set. The app then
    tries again every 2 minutes instead of backing off from 1 s. In that state, and whenever
    `status` is not `live`, Home and Market detail refresh quietly every 15 s while they are open
    (`LivePrices`, one refresh at a time). A failed quiet refresh keeps what is on screen and
    shows the stale banner. Live prices update cards in place and never reorder Home; the next
    load ranks it again.
  - In the dev flavour, `MockRealtimeService` sends deterministic ticks (a seeded walk from the
    fixture price, one every 2 s), so dev shows movement with no server.
- **Market detail.** It shows:
  - The header, then the chance with its change against `previousPrice`. The change is labelled
    up or down in text, not by colour alone.
  - The chart, with range tabs 1D, 1W, 1M and All. It plots `priceClose`, falling back to the bid
    and ask midpoint. Candles with neither are skipped. Fewer than two points shows an empty chart
    state. It opens on 1W. An answer for a range the user has already left is dropped. A failed
    chart says so with Retry and keeps the rest of the page.
  - The rules, the settlement sources, and the close time in local time (build prompt §10: on
    every market). A source shows its name, with its https host under it; the app has no browser
    package, so Sprint 3 opens no links.
  - A status badge when the market is not open. Buy Yes and Buy No are then disabled.
  - The AI brief teaser: Pro users open the brief (`Routes.aiBriefOf(ticker)`), others open Pro.
    Both are placeholders until Sprint 5.
  - Buy Yes and Buy No, which open the trade sheet route (`Routes.tradeSheetOf(ticker)`) with the
    side as a `MarketSide` argument. The route is a placeholder until Sprint 4.
  - `MarketViewed` is sent once per visit, after the first successful load.
  - An invalid ticker parameter shows "market not found", with no request sent.
- **Offline.** A failed refresh keeps the loaded data on screen, with an inline banner that the
  prices may be out of date. A failed first load shows the error view with Retry.
- **Kalshi attribution.** If `GET /config` sends `attributionText` (already in the config fixture),
  it is shown under market data on Home, Markets and Market detail. The app never writes its own
  (open question S3-3).
- **Analytics.** No personal data, and the search text is never sent. The events live in
  `core/`, so they carry plain strings.
  - `MarketViewed(ticker)`.
  - `MarketsFiltered(category)`: the category's API value, or `all`. Sent by the Markets chips
    and by Home's category shortcuts.
  - `MarketsSearched()`: when a new search runs, not on every keystroke.
  - `ChartRangeSelected(range)`: the range's API value, such as `1W`.
- **Tickers** are validated with the BFF's pattern, `^[A-Z0-9][A-Z0-9._-]{0,99}$`
  (`Validators.isMarketTicker`), in the binding before any request.

## 3. Backend contract additions (the BFF must implement these)

- `GET /markets` takes an optional `sort` (`volume`, `close_time`), and announces it with the
  `marketSort` flag in `GET /config`.
- `GET /config` may send `attributionText` for market data.
- Curation for Home (S3-2), for example `GET /discover` → `{featured, trending}`.
- Realtime: Kalshi keys in Secret Manager and `REALTIME_ENABLED=true`. Until then the app polls.

## 4. Files

New, under `lib/`:

- `core/realtime/`: `throttle.dart` (`LatestThrottle`) and `backoff.dart`. They know nothing of
  markets.
- `data/realtime/`: the services stream `MarketTick`, a data model, so they live in `data/` and
  `core/` stays free of `data/` imports.
  - `realtime_service.dart` (the interface and `RealtimeStatus`).
  - `live_prices.dart`: `LivePrices` watches a screen's tickers while the socket is live and
    polls while it is not. Home and Market detail use it.
  - `web_socket_realtime_service.dart` (with `RealtimeSocket`, the connector and
    `ioRealtimeConnector`, which wraps `IOWebSocketChannel` over the pinned client).
  - `mock_realtime_service.dart`.
  - `realtime_message.dart`.
- `app/formatters.dart`: price, chance, change in points, compact quantities, dates and times. It
  lives in `app/` because it formats data models, and `core/` must not depend on `data/`.
- `data/models/`:
  - `price.dart`: `Price` and `Quantity`.
  - `market.dart`: `MarketSummary`, `MarketDetail`, `MarketStatus`, `MarketSide`,
    `SettlementSource`.
  - `market_query.dart`.
  - `market_page.dart`.
  - `candle.dart`: `Candle`, `CandleRange`, `CandleSeries`.
  - `market_tick.dart`.
- `data/datasources/remote/markets_remote_data_source.dart`.
- `data/repositories/market_repository.dart` and `impl/market_repository_impl.dart`.
- `domain/discover.dart`.
- `app/widgets/`:
  - `market_card.dart`.
  - `price_pill.dart`.
  - `category_chips.dart`.
  - `app_navigation_bar.dart`.
  - `probability_chart.dart`: `ProbabilityChart` (a `CustomPainter`; the y axis fits the data in
    whole points, at least 10 apart) and `ChartRangeTabs`.
  - `stale_data_banner.dart`.
  - `attribution_note.dart`: the config's `attributionText`, or nothing.
  - `EmptyView` in `state_views.dart`.
- `modules/home/`, `modules/markets/`, `modules/market_detail/`: binding, view model and view
  each.

Changed:

- `core/errors/` (`NotFoundFailure`).
- `core/utils/validators.dart` (`isMarketTicker`).
- `core/config/feature_flags.dart` (`marketSort`).
- `data/models/app_config.dart` (`attributionText`).
- `core/services/analytics_service.dart`.
- `app/routes/app_pages.dart` (Home, Markets and Market detail become real).
- `app/bindings/` (the market repository, and the realtime service chosen by flavour).
- `app/translations/en_us.dart`.
- The mock routes: filter by `category` and `q`, page with `nextCursor`, and serve candles by
  `range`.
- The markets fixtures and their contract test, rewritten in the BFF's shapes.

## 5. Screens

- **Home:**
  - The featured market card and the trending list.
  - Category chips that open Markets filtered.
  - A Pro banner for users who are not Pro.
  - The practice disclaimer.
  - The navigation bar.
- **Markets:**
  - A search field, category chips, and the sort menu (only with `marketSort`).
  - Market cards with Yes and No price pills.
  - Infinite scroll and pull to refresh.
  - Empty states for no results and for no markets.
- **Market detail:** as in §2.
- Every screen works at 200% text, and every touch target is at least 44 pt. The chart has a
  semantics summary, for example "Chance over the last week: 38% to 43%".

## 6. Tests (build prompt §11)

- **Unit:**
  - `Price` parsing: exact, bounds, and malformed input.
  - Each model's `fromJson`, with good and malformed input, against the BFF's shapes.
  - The data source, against the mock interceptor and a recording client.
  - The repository: caches, refresh, failures, and 404 → `NotFoundFailure`.
  - `Discover.from`.
  - The throttle, with fake_async: at most 4 a second, and the latest wins.
  - The backoff: bounds, and jitter from a seeded `Random`.
  - The realtime service over a fake channel:
    - reference-counted subscriptions;
    - subscribing again after a reconnect;
    - dropped messages;
    - headers, and no token in the URL;
    - closing in the background;
    - the 503 path.
  - The mock realtime service is deterministic.
  - Every view model: each state transition, search debounce and stale responses, paging,
    filters, ticks applied, ranges, an invalid ticker, the Pro teaser, and polling while offline.
- **Widget:**
  - Every screen in each state, at 100% and 200% text.
  - Goldens for `MarketCard`, `PricePill` and `ProbabilityChart`.
- **Flow:** an onboarded user goes Launch → Home → Markets (search, filter) → Market detail (a
  range, a live tick) → Buy Yes opens the trade sheet route.
- **Coverage:** at least 80% for view models and repositories (aim for 100%).

## 7. Open questions

- **S3-1** How prices read in practice mode. The wireframe sets the layout; the unit must not
  suggest money. Until answered, a price is a whole number with no unit ("Yes 41"), from
  `Formatters.price` alone.
- **S3-2** How Home's featured and trending markets are chosen: server curation, or by 24-hour
  volume as now.
- **S3-3** The data attribution Kalshi requires, and where it must appear.

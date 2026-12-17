# Sprint 21 · Realistic mock data

The phone test on 2026-12-17 showed the dev flavour (`Env.useMockData`) can't
be used to try practice trading. Every market answers the same price history
and order book, so the chart and the trade price disagree with the headline
chance. Every order returns one canned fill, and the balance, portfolio,
alerts list and session reminder never change.

Files: `lib/data/datasources/mock/`, `lib/data/realtime/mock_realtime_service.dart`,
`lib/app/startup/app_services.dart`, tests and project_status.md. Stack the
app on sprint-20-quality-gates. Dev flavour only: staging and prod don't
build any of it. No new packages, fixtures in a new shape, backend changes,
analytics, storage or GitHub Actions. The JSON stays in the shapes of the
Sprint 4 and 5 specs, so the fixtures contract tests still hold.

- M0. One price per market. A new `MockMarketPrices` holds each market's
  current Yes price in whole cents. The mock live prices start a market's walk
  from it and write every tick back, and the mock API reads it. A market no
  one has watched yet is at its fixture's last price. The list and detail
  answers carry the current bid, ask and last price, with a one-cent spread
  each side.
- M1. Price history and order book per market. Candles are a walk seeded by
  the ticker that ends at the current price: 24 hourly candles for 1D, 7 days
  of 4-hour candles for 1W, 30 daily for 1M and 90 daily for ALL, ending now.
  The order book has three levels each side around the current price, so the
  implied Yes ask is one cent above it and the implied No ask matches.
- M2. Practice trading that remembers. A new `MockPracticeState` starts from
  the portfolio, activity, alerts and limits fixtures and changes with what
  the user does:
  - An order fills at the current implied ask for as many whole contracts as
    the amount covers, as `OrderEstimate` counts them. Its cost leaves the
    balance, it is added to the market's position and to the activity.
  - Too little balance is 409 `insufficient_balance`, a market that isn't
    open is 409 `market_closed`, and an amount below one contract is 400
    `invalid_order`.
  - There is one position per market. Buying the other side first sells the
    held position at its bid, as a sell in the activity.
  - The portfolio and position answers value open positions at the current
    bid. Closing sells the whole position at the bid, credits the balance and
    adds a sell. The settled sample position stays as it is.
  - The same `Idempotency-Key` returns the same fill or close, as the spec
    says, without trading twice.
- M3. Alerts and reminders that read back. A created alert is listed until
  it is deleted, and the session reminder reads back what was set.
- M4. Signing out (or a lost session) puts the practice state back to the
  fixtures, as a new account would start.
- M5. Tests for each rule, an end-to-end run through the mock API (order,
  portfolio, close), then a check on the phone, the full app checks, and a
  stacked draft review.

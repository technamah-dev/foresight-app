# Sprint 23 · What the Kalshi data licence requires

On 18 December 2026 the owner applied for Kalshi's Data License Agreement
(display and internal use), as TechNamah LLP, for Display Data Usage only. Its
key terms are in `docs/Foresight_Project_Context.md` §8. This sprint does the
two pieces of work it needs that wait on no one: items F1 and F2 in
`docs/OWNER_DECISIONS.md`. The owner asked for them on 18 December 2026.

Branches: app `sprint-23-data-licence` (stacked on `docs-launch-decisions`,
PR #24) and backend `sprint-23-market-protection` (from `main`). No new
packages, GCP services, analytics or GitHub Actions.

## F1 · App: credit Kalshi and label past prices

- F1-1. Every screen that shows Kalshi data shows **"Powered by Kalshi
  Research"** (§7b(i)). `AttributionNote` shows the fixed legend, and it's
  never blank. On Home, Markets and market detail, which already read
  `GET /config`, the config's attribution text replaces it when the backend
  sends one ("or other attribution communicated by Kalshi"). The other screens
  always show the fixed legend.
- F1-2. Screens: Home, Markets, market detail, the trade sheet, Saved markets,
  Portfolio, Position, the order result and the AI brief. On Markets, whose
  list pages without end, the credit sits above the list so it's on screen
  without scrolling to the bottom. Elsewhere it sits under the data, next to
  the practice disclaimer, as on the Sprint 3 screens.
- F1-3. The market chart is labelled **"Price history"**, since its earlier
  points are past prices (§7b(iii)). Data kept while offline is already
  labelled by the offline banner (Sprint 18).
- F1-4. Tests: the legend shows with no text, and config text replaces it;
  each listed screen shows it; on Markets it sits above the first market; the
  chart label shows and keeps the chart's spoken description apart (the chart
  card merges its children for screen readers, so the label is its own
  heading). The screen checks pass at 100% and 200% text, in light and dark.

## F2 · Backend: no open market data feed

The licence forbids making the data available through an API or feed that
others could use (§3e(i)), and asks for safeguards against bulk download and
systematic extraction (§7a(ii)). The backend already sends no-store, has no
bulk endpoint, caps list pages at 100 markets and limits each client to 120
requests a minute.

- F2-1. **Production fails closed.** With `APP_ENV=prod`, the server refuses to
  start unless `APP_CHECK_MODE=enforce`, so only the genuine app can read
  market data.
- F2-2. **Paging limit.** The market list allows fewer requests a minute per
  client than the other routes (`MARKET_LIST_RATE_LIMIT_PER_MINUTE`, default
  30), so walking every page is slow. Opening a market isn't affected.
- F2-3. **Staging stays in monitor mode** until the App Check console steps are
  done (project_status question 7: debug tokens for dev and staging, Play
  Integrity for release). Enforcing before then would cut off the staging app.
  The deploy script says so next to the setting.
- F2-4. Tests: the prod guard, the list limit (429 with the usual error body)
  and that detail routes keep the global limit, then the full backend check.
  Staging is redeployed (with a smoke test) once the owner merges the PR.

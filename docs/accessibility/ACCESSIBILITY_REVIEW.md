# Sprint 7 accessibility review

15 December 2026 · I3 · Flutter 3.47.5 · Light theme

## Findings and fixes

| Finding | Change | Regression check |
| --- | --- | --- |
| “No” on `#FFEBDD` measured 4.48:1. | Darkened `#C2410C` to `#C1400C` for 4.54:1. | [Token tests](../../test/app/theme/contrast_test.dart) and visual snapshots of the price pill, market card and side toggle. |
| Muted text on `#F1F5F9` measured 4.34:1. | Darkened `#64748B` to `#617188` for 4.54:1. | Both approved changes remove the former exceptions. The token tests compare unrounded ratios against 4.5:1. |
| The date picker exposed its label and tap action without a button role. | Added the role and preserved the field name and selected date. | [Age and risk](../../test/modules/age_risk/age_risk_view_test.dart) checks semantics before and after selection. |

## Design follow-up, 16 December

The [redesign](../design/README.md) uses muted text #55647C on #E9EEFA. The No colors are unchanged. A contrast test checks both text colors over the gradient stops with the contour tint applied. The market-card tests also exercise the bundled Inter fonts at 200%, confirm one labeled action in both card variants and ensure that no bar appears when a chance is unavailable. The chart failure message can expand past the usual plot height to accommodate large text.

## What the tests cover

All 30 module views have [tests](../../test/modules) that use the [shared screen check](../../test/helpers/screen_harness.dart).
It runs Flutter's Android and iOS tap target guidelines (48 and 44 logical pixels respectively),
labelled tap target guideline and text contrast guideline on the visible screen.
The [app tests](../../test/app/app_test.dart) also cover the required update and device warning.

- The tests cover onboarding errors, populated search, the sort menu,
  enabled form actions, scrolled content and the five hidden Phase 2 views with fakes.
- [Welcome](../../test/modules/welcome/welcome_view_test.dart) checks Tab order, focus and Enter
  activation for both actions. [Markets](../../test/modules/markets/markets_view_test.dart) checks
  that Escape closes the sort menu and preserves the order.
- Each module includes a layout check at 200% text. The [bottom bar](../../lib/app/widgets/app_navigation_bar.dart)
  still caps its four labels at 130%. A passing layout test can miss truncated text.

Run `flutter test test/modules test/app` for the app and module suites or `tool/check.sh` for the full local checks.
When adding a screen, call `expectAccessibleScreen(tester)` after the UI settles and repeat after
scrolling to important actions. The helper checks only the current viewport.

## Device checks still needed

These are automated widget and colour tests. No live TalkBack or VoiceOver session was run.

1. With TalkBack, follow onboarding through the date picker. Confirm the selected date and validation
   errors are announced. Verify that focus stays inside the app lock while locked.
2. At large system text sizes, inspect phone fields, the four navigation labels and the trade
   confirmation on a small screen. Confirm that field boundaries remain distinct. The refreshed outline
   (#7987A2) measures 3.62:1 on white and 3.35:1 on the page background.
3. When iOS testing resumes, repeat the flow with VoiceOver and check focus after closing a menu.

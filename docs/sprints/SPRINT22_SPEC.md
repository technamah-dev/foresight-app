# Sprint 22 · Dark theme

The context doc has light design tokens only. On 2026-12-17 the owner
approved a dark palette drawn for review on the design canvas
"Foresight dark theme proposal": one dark partner per light token, every
text pairing at WCAG AA (4.5:1) and every outline at 3:1.

Files: `lib/app/theme/` (colours, theme, semantic colours),
`lib/app/app.dart`, `lib/app/widgets/brand.dart`, tests and
project_status.md. Stack the app on sprint-21-mock-data. No new packages,
backend changes, analytics, storage, in-app setting or GitHub Actions.

- D0. The approved tokens, as `AppDarkColors`:

  | Role | Light | Dark |
  | --- | --- | --- |
  | Background (scaffold) | `#F4F6FC` | `#0F172A` |
  | Cards and sheets | `#FFFFFF` | `#162033` |
  | Muted surface | `#E9EEFA` | `#1E293B` |
  | Text | `#0F172A` | `#F1F5F9` |
  | Secondary text | `#475569` | `#CBD5E1` |
  | Muted text | `#55647C` | `#94A3B8` |
  | Border / strong border | `#E2E8F0` / `#7987A2` | `#263449` / `#6B7A93` |
  | Selected fill, text on it | `#0F172A`, `#FFFFFF` | `#E2E8F0`, `#0F172A` |
  | Yes on container | `#1D4ED8` on `#E0E9FF` | `#8AB4FF` on `#1A2A55` |
  | No on container | `#C1400C` on `#FFEBDD` | `#FF9F6E` on `#3F2114` |
  | Pro on container / subtle | `#5B21B6` on `#F1ECFF` / `#F6F2FF` | `#C7B5FF` on `#2C2150` / `#221A40` |
  | Warning on container | `#9A3412` on `#FFF1E8` | `#FDBA8C` on `#3A1E12` |
  | Text on Yes, No, Pro, warning fills | `#FFFFFF` | `#0B1120` |

- D1. `AppTheme.dark` builds from the same `_build` as the light theme, with a
  dark `ColorScheme` that sets every role and `SemanticColors.dark`. The app
  follows the phone's dark-mode setting (`ThemeMode.system`).
- D2. The brand panels (`Spotlight`: Welcome, the featured market, Profile,
  Pro, invite and position heroes) and the Foresight mark keep their light
  colours in both modes, as approved.
- D3. Tests: the dark scheme's pairings meet the contrast targets, the app
  switches with the platform brightness, the brand panels stay light, and the
  main screens pass the tap target, label and contrast guidelines in dark at
  100% and 200% text. Then a check on the phone, the full app checks, and a
  stacked draft review.

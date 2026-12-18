# Sprint 24 · Theme setting

The owner asked on 18 December 2026 for a light and dark theme option in the
settings. Sprint 22 made the app follow the phone's dark-mode setting with no
in-app switch (spec D1); this sprint adds the switch.

Branch `sprint-24-theme-setting`, stacked on `sprint-23-credit-fix` (PR #27).
App only. No new packages.

## Files

- `lib/core/services/theme_service.dart` (new): `ThemeChoice` and
  `ThemeService`.
- `lib/core/security/secure_storage_service.dart`: `SecureKey.themeChoice`.
- `lib/app/startup/app_services.dart`, `lib/app/bindings/initial_binding.dart`,
  `lib/app/bootstrap.dart`, `lib/app/app.dart`: build, load, register and apply
  it.
- `lib/modules/profile/`: the setting.
- `lib/app/translations/en_us.dart`: four strings.
- Tests for each, and `test/helpers` fakes.

## T1 · The choice

- T1-1. Three choices: **Same as phone** (the default, today's behaviour),
  **Light** and **Dark**.
- T1-2. Saved on the device under `SecureKey.themeChoice` ('system', 'light'
  or 'dark'); missing or unknown means Same as phone. It's read before the
  first frame, so the app never opens in the wrong theme.
- T1-3. It's a device preference, not part of the account: signing out and
  account deletion keep it (`wipe()` skips it), like a phone's own setting.
- T1-4. A failed save still applies the choice for this session and is logged
  (key name and error type only), never shown as an error.

## T2 · Applying it

- T2-1. `ForesightApp` takes the `ThemeService` and sets `themeMode` from it,
  so a change applies at once on every screen, the app lock included. Without
  one (some tests), the app follows the phone as before.
- T2-2. The brand panels and the Foresight mark keep their light colours in
  every choice, as in Sprint 22.

## T3 · Profile

- T3-1. A **Theme** row in Profile's settings card, after the app lock, with
  the current choice as its subtitle. Tapping it opens a dialog with the three
  choices as radio buttons; picking one applies it and closes the dialog.
- T3-2. Screen readers hear the row as a button with its current choice, and
  each choice as a radio button with its state.
- T3-3. Tests: loading, saving, unknown values, a failed save, sign-out
  keeping it; the app switching theme when the choice changes; the Profile row,
  the dialog and its accessibility at 100% and 200% text, light and dark.

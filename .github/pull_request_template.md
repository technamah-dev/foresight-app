## What changed

<!-- One or two sentences. Link the sprint or issue. -->

## How it was tested

<!-- Run tool/check.sh locally (there is no CI) and paste its last line. Add devices or simulators used and the flavour (dev / staging / prod). -->

## Code review checklist

From the build spec (docs/Foresight_Flutter_Build_Prompt.md, section 11). Tick each box, or write why it does not apply.

- [ ] No secrets in code (no API keys, tokens, keystores, `.env` files or Firebase service-account files)
- [ ] No logic in views (views only render state and forward events to the ViewModel)
- [ ] All strings translated (every user-visible string is a key in `lib/app/translations/en_us.dart` used with `.tr`)
- [ ] Accessibility labels present (semantic labels on icons, images and custom controls)
- [ ] Security items from section 9 of the build spec that apply to this change are covered
  (storage, crypto, auth and sessions, network and pinning, platform, code quality, resilience,
  privacy, logging, supply chain; write "n/a" for areas this change does not touch)

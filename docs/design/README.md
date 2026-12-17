# Foresight mobile design

16 December 2026 · Flutter 3.47.5 · Light theme

## Markets and portfolio

![Home, Markets, Market detail, Trade, Position, Portfolio, Activity and Profile](markets.png)

## Onboarding and account features

![Welcome, sign up, verification, region check, alerts, order confirmation, invite friends and reminders](onboarding.png)

These are Flutter renders at 400 × 900 logical pixels using the development fixtures and fake services. The sample quotes, historical chart, order estimate and fill come from separate fixtures. The images illustrate the interface and do not represent a single live order or real account.

## Design decisions

- **Discovery.** The featured question gets the strongest contrast. Other markets use a shared white card. On each card the chance and the two available prices have separate labels. The bar tracks the exact chance on a 0–100% scale and disappears when the value is missing. The card is one accessible button.
- **Trade.** The selected side keeps its check mark. Quick amounts highlight the entered value. Financial details use aligned figures and a separate row per value. The practice disclaimer stays visible in the flow.
- **Portfolio and profile.** The balance and identity panels use the same background as the featured question. Account actions sit in a separate group from preferences. Destructive actions retain their warning color.
- **Brand.** The mark combines two arcs with a central point. The in-app mark and native launchers share the geometry in [ForesightPainter](../../lib/app/widgets/brand.dart). The decorative curves on the dark panels carry no data.
- **Typography.** The app bundles [Inter](../../assets/fonts/README.md). The [color and sizing tokens](../Foresight_Project_Context.md#design-tokens-december-ui-refresh) apply to every route. Widgets use the Flutter theme and semantic color pairs.
- **Testing.** The [visual regression tests](../../test/app/widgets) load the same font weights and Material glyphs as the app. Review changes to the eight reference images when the visual design changes. The [accessibility review](../accessibility/ACCESSIBILITY_REVIEW.md) describes coverage and manual checks.

## Research references

[Mostafijur Rahman’s Dribbble dashboard](https://dribbble.com/shots/27784135-Prediction-Market-Dashboard-Design) informed how probability, time ranges and outcome prices sit together. The [TradeX project description on Behance](https://www.behance.net/gallery/248037297/TradeX-Finance-Trading-Mobile-App-UI-UX) emphasizes quick portfolio reading. [Mobbin’s mobile chart collection](https://mobbin.com/explore/mobile/screens/charts) includes chart and segmented control combinations. [Refero’s Origin profile](https://refero.design/styles/f153be24-603b-43bb-ba54-6eafaa4ffe60) provided a reference for contrast and spacing in finance software. The app artwork and components were drawn and implemented for Foresight.

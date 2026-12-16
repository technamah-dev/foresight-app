# Foresight store listings

16 December 2026 · Sprint 7 I6 · English (US) · Phase 1

**Draft for review. Hold submission.** The text below describes the intended practice release. Confirm each claim against the production build and backend before publishing. The [release worksheet](DATA_SAFETY.md) explains the staging and mock limitations. Only the public fields and description belong in the storefront.

## Google Play

| Field | Proposed text |
| --- | --- |
| App name | Foresight: Practice Forecasts |
| Short description | Make Yes or No forecasts with free practice points. No real money. |
| App type and category | App · Education |
| Full description | Use the shared description below. Append the Android paragraph only if Pro is available. |

## Apple App Store

| Field | Proposed text |
| --- | --- |
| Name | Foresight |
| Subtitle | Practice event forecasting |
| Category | Education (primary) |
| Promotional text | How often do your predictions hold up? Follow a question, make a practice forecast and check your score after the result. No real money. |
| Keywords | prediction,probability,markets,economy,weather,culture,crypto,charts,accuracy,portfolio |
| Description | Use the shared description without the Pro paragraph. |

## Shared description

```text
Will inflation rise next month? Will a film win an award? With Foresight, you can compare your prediction with the market's estimate, then see how it turns out.

Foresight is for adults practicing with free points. Practice points have no cash value. You can't buy, sell, transfer or cash them out. There is no real-money trading and there are no cash prizes.

Pick a question
Explore economy, crypto, culture and weather. Search for a topic, check when the market closes and read the rules that determine the result.

Make a forecast
See how the estimated chance has changed over time. Choose Yes or No and enter a practice amount. Review the estimated number of shares, maximum payout and maximum loss in points before you confirm.

Check your results
Follow open forecasts in your portfolio. Review past trades in Activity and see your forecast score after a question is settled. A lower score means your predictions were closer to the outcomes.

Set a session reminder to help you take a break.

You need an account and must meet the minimum age for your region. Availability varies by region.
```

### Optional Android paragraph

```text
An optional paid Foresight Pro subscription adds AI briefs with key dates and sources, plus alerts at a price you choose. The subscription does not buy practice points.
```

Use only after verifying Google Play Billing, purchase restoration, entitlements, brief sources, alert delivery and approved subscription terms. The development store uses placeholder prices. Keep Pro out of iOS copy until purchases work there. See the [implementation notes](../../README.md#engagement) and [Pro view](../../lib/modules/pro/pro_view.dart).

## Category and content rating notes

Education is proposed because users practice estimating probabilities and get feedback after events resolve. [TODO: Owner and counsel to confirm category, distribution regions and local age thresholds for both stores.]

- Target adults only. Use 18 as the minimum and 21 where required. Verify the [regional age gate](../../lib/modules/age_risk/age_risk_view_model.dart) against the release configuration. A store rating cannot enforce a higher local minimum on its own.
- **Google Play.** Select only the 18 and over target audience. Complete the [content rating questionnaire](https://support.google.com/googleplay/android-developer/answer/9859655?hl=en) for the shipping build. Record the resulting regional ratings separately from audience targeting.
- **Apple.** Complete the [age rating questions](https://developer.apple.com/help/app-store-connect/manage-app-information/set-an-app-age-rating/). Choose a higher age rating if needed to meet the adult minimum. Review regional results before enabling distribution.
- Disclose the Yes/No event contracts, prices, simulated trades, point payouts and losses, friends leaderboard, and any paid digital features. Assess simulated gambling and contests against each questionnaire's wording. Free points alone do not settle those answers. No deposits, withdrawals, cash prizes, purchasable points or real-money orders are available in Phase 1. Verify the [Phase 2 guards](../../README.md#phase-2-shells) in the release build.
- [TODO: Owner and counsel to review questionnaire answers, actual ratings, event content and market data display rights before submission.]

## Screenshot plan for both stores

Capture each platform separately using its release candidate and an approved demonstration account. Captions are suggestions. Keep practice labels, source attribution and risk information readable.

| Order | Screen | Caption | What to show |
| --- | --- | --- | --- |
| 1 | Home | Start with a question | Featured event, Practice label and visible Yes and No prices |
| 2 | Markets | Find a topic you follow | A category filter and two or more readable questions |
| 3 | Market detail | See how the odds changed | A populated probability chart, time range and closing date |
| 4 | Trade | Review a practice forecast | Selected side, points, estimated payout and loss, and no-cash-value disclosure |
| 5 | Portfolio | Check your forecast score | Practice balance and score after a resolved forecast |
| 6 | Activity | Look back at your decisions | The same forecast and its settled result in the history |

Use the [design gallery](../design/README.md) for framing only. Its fixtures have independent prices and fills. Use one consistent example with cleared content. Exclude personal information, placeholder copy, debug banners, restricted regions and hidden real-money screens. Trade is screenshot-protected. Preserve that protection and use an approved isolated rendering workflow with synthetic data, or substitute the session reminders screen with the caption “Choose when to take a break.” Check [Play asset requirements](https://support.google.com/googleplay/android-developer/answer/9866151?hl=en) and [Apple screenshot specifications](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications/) at capture time.

## Release handoff

- [TODO: Owner and counsel to approve the final English listing, app names, screenshot captions and any Pro wording under S7-4.]
- [TODO: Public HTTPS privacy policy URL for both stores and the app's PRIVACY_POLICY_URL setting.] Reconcile the [Play Data safety draft](DATA_SAFETY.md) and Apple privacy answers with actual data handling.
- [TODO: Public support email for Google Play, support URL for Apple and public account deletion URL for Play.]
- [TODO: Supply reviewer access instructions and working review credentials in the private console fields.] Keep credentials out of this repository. Verify sign-in, age checks, disclosures and practice orders against the production service.

Check edits against [Google Play listing limits](https://support.google.com/googleplay/android-developer/answer/9859152?hl=en), [Apple app information](https://developer.apple.com/help/app-store-connect/reference/app-information/app-information) and [Apple version metadata](https://developer.apple.com/help/app-store-connect/reference/app-information/platform-version-information).

import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:foresight/core/utils/logger.dart';

/// A product analytics event. None carries personal data: no ids, contact
/// details, dates of birth, regions, locations or free text.
sealed class AnalyticsEvent {
  const AnalyticsEvent(this.name);

  final String name;

  Map<String, Object> get parameters => const <String, Object>{};
}

final class OnboardingStarted extends AnalyticsEvent {
  const OnboardingStarted() : super('onboarding_started');
}

final class OtpRequested extends AnalyticsEvent {
  const OtpRequested({required this.byPhone}) : super('otp_requested');

  final bool byPhone;

  @override
  Map<String, Object> get parameters => <String, Object>{
    'channel': byPhone ? 'phone' : 'email',
  };
}

final class SignedIn extends AnalyticsEvent {
  const SignedIn({required this.newUser}) : super('signed_in');

  final bool newUser;

  @override
  Map<String, Object> get parameters => <String, Object>{'new_user': newUser};
}

final class RegionChecked extends AnalyticsEvent {
  const RegionChecked({
    required this.practiceAllowed,
    required this.realMoneyAllowed,
  }) : super('region_checked');

  final bool practiceAllowed;
  final bool realMoneyAllowed;

  @override
  Map<String, Object> get parameters => <String, Object>{
    'practice_allowed': practiceAllowed,
    'real_money_allowed': realMoneyAllowed,
  };
}

final class RealMoneyNotifyRequested extends AnalyticsEvent {
  const RealMoneyNotifyRequested() : super('real_money_notify_requested');
}

final class DisclosuresAccepted extends AnalyticsEvent {
  const DisclosuresAccepted() : super('disclosures_accepted');
}

final class AccountDeleted extends AnalyticsEvent {
  const AccountDeleted() : super('account_deleted');
}

/// A market's detail opened. Tickers name public markets, not people.
final class MarketViewed extends AnalyticsEvent {
  const MarketViewed({required this.ticker}) : super('market_viewed');

  final String ticker;

  @override
  Map<String, Object> get parameters => <String, Object>{'ticker': ticker};
}

/// The market list was filtered by [category]: a category's API value, or
/// `all`.
final class MarketsFiltered extends AnalyticsEvent {
  const MarketsFiltered({required this.category}) : super('markets_filtered');

  final String category;

  @override
  Map<String, Object> get parameters => <String, Object>{'category': category};
}

/// A search ran. The search text is never sent.
final class MarketsSearched extends AnalyticsEvent {
  const MarketsSearched() : super('markets_searched');
}

/// A chart range was picked: a range's API value, such as `1W`.
final class ChartRangeSelected extends AnalyticsEvent {
  const ChartRangeSelected({required this.range})
    : super('chart_range_selected');

  final String range;

  @override
  Map<String, Object> get parameters => <String, Object>{'range': range};
}

/// The trade sheet opened on [side] of [ticker]. No amounts or balances.
final class TradeSheetOpened extends AnalyticsEvent {
  const TradeSheetOpened({required this.ticker, required this.side})
    : super('trade_sheet_opened');

  final String ticker;

  /// `yes` or `no`.
  final String side;

  @override
  Map<String, Object> get parameters => <String, Object>{
    'ticker': ticker,
    'side': side,
  };
}

/// A practice order filled. No amounts or balances.
final class PracticeOrderPlaced extends AnalyticsEvent {
  const PracticeOrderPlaced({required this.ticker, required this.side})
    : super('practice_order_placed');

  final String ticker;

  /// `yes` or `no`.
  final String side;

  @override
  Map<String, Object> get parameters => <String, Object>{
    'ticker': ticker,
    'side': side,
  };
}

/// A practice position was sold early.
final class PositionClosed extends AnalyticsEvent {
  const PositionClosed({required this.ticker}) : super('position_closed');

  final String ticker;

  @override
  Map<String, Object> get parameters => <String, Object>{'ticker': ticker};
}

final class PortfolioViewed extends AnalyticsEvent {
  const PortfolioViewed() : super('portfolio_viewed');
}

final class AlertCreated extends AnalyticsEvent {
  const AlertCreated({required this.ticker, required this.type})
    : super('alert_created');

  final String ticker;

  /// The alert type's wire name, such as `price_move`.
  final String type;

  @override
  Map<String, Object> get parameters => <String, Object>{
    'ticker': ticker,
    'type': type,
  };
}

final class AlertDeleted extends AnalyticsEvent {
  const AlertDeleted({required this.type}) : super('alert_deleted');

  final String type;

  @override
  Map<String, Object> get parameters => <String, Object>{'type': type};
}

final class AiBriefViewed extends AnalyticsEvent {
  const AiBriefViewed({required this.ticker}) : super('ai_brief_viewed');

  final String ticker;

  @override
  Map<String, Object> get parameters => <String, Object>{'ticker': ticker};
}

final class PaywallViewed extends AnalyticsEvent {
  const PaywallViewed({required this.source}) : super('paywall_viewed');

  /// Where the paywall was opened from, such as `profile`.
  final String source;

  @override
  Map<String, Object> get parameters => <String, Object>{'source': source};
}

final class ProPurchased extends AnalyticsEvent {
  const ProPurchased({required this.plan}) : super('pro_purchased');

  /// `monthly` or `yearly`; never a price.
  final String plan;

  @override
  Map<String, Object> get parameters => <String, Object>{'plan': plan};
}

/// Never carries the code: it identifies the user.
final class InviteCodeCopied extends AnalyticsEvent {
  const InviteCodeCopied() : super('invite_code_copied');
}

final class ReferralRedeemed extends AnalyticsEvent {
  const ReferralRedeemed() : super('referral_redeemed');
}

final class SessionReminderShown extends AnalyticsEvent {
  const SessionReminderShown({required this.minutes})
    : super('session_reminder_shown');

  /// How long the session had lasted.
  final int minutes;

  @override
  Map<String, Object> get parameters => <String, Object>{'minutes': minutes};
}

abstract interface class AnalyticsService {
  void track(AnalyticsEvent event);
}

/// Until an analytics provider is chosen, events are only logged by name, and
/// only in debug and profile builds.
// TODO(owner): choose the analytics provider and respect the user's consent.
final class DebugAnalyticsService implements AnalyticsService {
  const DebugAnalyticsService({
    this._logger = const SilentLogger(),
    this._enabled = !kReleaseMode,
  });

  final AppLogger _logger;
  final bool _enabled;

  @override
  void track(AnalyticsEvent event) {
    if (_enabled) _logger.debug('analytics: ${event.name}');
  }
}

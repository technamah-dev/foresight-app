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

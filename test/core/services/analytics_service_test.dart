import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/services/analytics_service.dart';
import 'package:foresight/core/utils/logger.dart';

import '../../helpers/recording_logger.dart';

void main() {
  const events = <AnalyticsEvent>[
    OnboardingStarted(),
    OtpRequested(byPhone: true),
    OtpRequested(byPhone: false),
    SignedIn(newUser: true),
    RegionChecked(practiceAllowed: true, realMoneyAllowed: false),
    RealMoneyNotifyRequested(),
    DisclosuresAccepted(),
    AccountDeleted(),
    MarketViewed(ticker: 'SAMPLE-IDX-27JAN13'),
    MarketsFiltered(category: 'economy'),
    MarketsFiltered(category: 'all'),
    MarketsSearched(),
    ChartRangeSelected(range: '1W'),
    TradeSheetOpened(ticker: 'SAMPLE-CPI-27JAN', side: 'yes'),
    PracticeOrderPlaced(ticker: 'SAMPLE-CPI-27JAN', side: 'no'),
    PositionClosed(ticker: 'SAMPLE-CPI-27JAN'),
    PortfolioViewed(),
    AlertCreated(ticker: 'SAMPLE-CPI-27JAN', type: 'price_move'),
    AlertDeleted(type: 'result'),
    AiBriefViewed(ticker: 'SAMPLE-CPI-27JAN'),
    PaywallViewed(source: 'profile'),
    ProPurchased(plan: 'yearly'),
    InviteCodeCopied(),
    ReferralRedeemed(),
    SessionReminderShown(minutes: 30),
  ];

  test('every event has a snake_case name', () {
    for (final event in events) {
      expect(event.name, matches(RegExp(r'^[a-z]+(_[a-z]+)*$')));
    }
  });

  test('parameters are flags and fixed words only, never personal data', () {
    expect(const OnboardingStarted().parameters, isEmpty);
    expect(const OtpRequested(byPhone: true).parameters, <String, Object>{
      'channel': 'phone',
    });
    expect(const OtpRequested(byPhone: false).parameters, <String, Object>{
      'channel': 'email',
    });
    expect(const SignedIn(newUser: false).parameters, <String, Object>{
      'new_user': false,
    });
    expect(
      const RegionChecked(
        practiceAllowed: false,
        realMoneyAllowed: true,
      ).parameters,
      <String, Object>{'practice_allowed': false, 'real_money_allowed': true},
    );
    expect(
      const MarketViewed(ticker: 'SAMPLE-IDX-27JAN13').parameters,
      <String, Object>{'ticker': 'SAMPLE-IDX-27JAN13'},
    );
    expect(
      const MarketsFiltered(category: 'crypto').parameters,
      <String, Object>{'category': 'crypto'},
    );
    expect(const MarketsSearched().parameters, isEmpty);
    expect(
      const AlertCreated(ticker: 'SAMPLE-X', type: 'price_above').parameters,
      <String, Object>{'ticker': 'SAMPLE-X', 'type': 'price_above'},
    );
    expect(
      const AlertDeleted(type: 'closing_soon').parameters,
      <String, Object>{'type': 'closing_soon'},
    );
    expect(const AiBriefViewed(ticker: 'SAMPLE-X').parameters, <String, Object>{
      'ticker': 'SAMPLE-X',
    });
    expect(
      const PaywallViewed(source: 'brief_teaser').parameters,
      <String, Object>{'source': 'brief_teaser'},
    );
    expect(const ProPurchased(plan: 'monthly').parameters, <String, Object>{
      'plan': 'monthly',
    });
    expect(const InviteCodeCopied().parameters, isEmpty);
    expect(const ReferralRedeemed().parameters, isEmpty);
    expect(const SessionReminderShown(minutes: 60).parameters, <String, Object>{
      'minutes': 60,
    });
    expect(const ChartRangeSelected(range: 'ALL').parameters, <String, Object>{
      'range': 'ALL',
    });
    expect(
      const TradeSheetOpened(ticker: 'SAMPLE-X', side: 'yes').parameters,
      <String, Object>{'ticker': 'SAMPLE-X', 'side': 'yes'},
    );
    expect(
      const PracticeOrderPlaced(ticker: 'SAMPLE-X', side: 'no').parameters,
      <String, Object>{'ticker': 'SAMPLE-X', 'side': 'no'},
    );
    expect(
      const PositionClosed(ticker: 'SAMPLE-X').parameters,
      <String, Object>{'ticker': 'SAMPLE-X'},
    );
    expect(const PortfolioViewed().parameters, isEmpty);
    const words = <String>[
      'yes',
      'no',
      'phone',
      'email',
      'all',
      'economy',
      'crypto',
      'culture',
      'weather',
      '1D',
      '1W',
      '1M',
      'ALL',
      'price_move',
      'result',
      'closing_soon',
      'price_above',
      'price_below',
      'home_banner',
      'brief_teaser',
      'custom_alert',
      'profile',
      'monthly',
      'yearly',
    ];
    final ticker = RegExp(r'^[A-Z0-9][A-Z0-9._-]{0,99}$');
    for (final event in events) {
      for (final MapEntry(:key, :value) in event.parameters.entries) {
        if (key == 'ticker') {
          expect(value, isA<String>().having(ticker.hasMatch, 'ticker', true));
        } else if (key == 'minutes') {
          expect(value, isA<int>());
        } else {
          expect(value, anyOf(isA<bool>(), isIn(words)), reason: key);
        }
      }
    }
  });

  group('DebugAnalyticsService', () {
    test('logs only the event name at debug level outside release', () {
      final logger = RecordingLogger();

      DebugAnalyticsService(logger: logger)
          .track(const OtpRequested(byPhone: true));

      expect(logger.messagesAt(LogLevel.debug), <String>[
        'analytics: otp_requested',
      ]);
    });

    test('is silent when disabled (release builds)', () {
      final logger = RecordingLogger();

      DebugAnalyticsService(
        logger: logger,
        enabled: false,
      ).track(const AccountDeleted());

      expect(logger.records, isEmpty);
    });

    test('defaults to a silent logger', () {
      expect(
        () => const DebugAnalyticsService().track(const AccountDeleted()),
        returnsNormally,
      );
    });
  });
}

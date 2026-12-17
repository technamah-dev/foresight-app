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
    for (final event in events) {
      for (final value in event.parameters.values) {
        expect(value, anyOf(isA<bool>(), isIn(<String>['phone', 'email'])));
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

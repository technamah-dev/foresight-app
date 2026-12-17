import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/translations/en_us.dart';
import 'package:foresight/core/security/biometric_service.dart';

import '../../helpers/app_failures.dart';

void main() {
  group('enUs', () {
    test('keys are dotted lower_snake_case', () {
      final pattern = RegExp(r'^[a-z0-9_]+(\.[a-z0-9_]+)+$');
      for (final key in enUs.keys) {
        expect(pattern.hasMatch(key), isTrue, reason: key);
      }
    });

    test('keys are sorted alphabetically', () {
      expect(enUs.keys.toList(), enUs.keys.toList()..sort());
    });

    test('no value is empty or padded', () {
      for (final MapEntry(:key, :value) in enUs.entries) {
        expect(value.trim(), isNotEmpty, reason: key);
        expect(value, value.trim(), reason: key);
      }
    });

    test("has every AppFailure case's default message key", () {
      for (final failure in allAppFailures) {
        expect(enUs, contains(failure.messageKey));
      }
    });

    test('has the app lock copy', () {
      const keys = <String>[
        'app_lock.failed',
        'app_lock.icon_label',
        'app_lock.locked_out',
        'app_lock.message',
        'app_lock.title',
        'app_lock.unlock',
      ];
      for (final key in keys) {
        expect(enUs, contains(key));
      }
    });

    test('has every biometric prompt reason', () {
      for (final reason in BiometricReason.values) {
        expect(enUs, contains(reason.messageKey), reason: reason.name);
      }
    });

    test('has a title for every routed module', () {
      const modules = <String>[
        'welcome',
        'sign_up',
        'otp',
        'region_check',
        'age_risk',
        'home',
        'markets',
        'market_detail',
        'trade_sheet',
        'ai_brief',
        'order_result',
        'portfolio',
        'position',
        'payout',
        'activity',
        'alerts',
        'pro',
        'referral',
        'profile',
        'limits',
        'account_deletion',
        'not_found',
      ];
      for (final module in modules) {
        expect(enUs, contains('$module.title'));
      }
    });

    test('has the shared keys', () {
      expect(enUs['app.name'], 'Foresight');
      expect(enUs, contains('common.retry'));
      expect(enUs, contains('not_found.body'));
      expect(enUs, contains('not_found.go_home'));
    });

    test('the sprint placeholder takes a @sprint parameter', () {
      expect(enUs['placeholder.coming_in_sprint'], contains('@sprint'));
    });

    test('never suggests a VPN', () {
      for (final MapEntry(:key, :value) in enUs.entries) {
        expect(value.toLowerCase(), isNot(contains('vpn')), reason: key);
      }
    });
  });
}

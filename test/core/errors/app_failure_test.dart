import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/translations/en_us.dart';
import 'package:foresight/core/errors/app_exception.dart';
import 'package:foresight/core/errors/app_failure.dart';

import '../../helpers/app_failures.dart';

// Exhaustive on purpose: adding a case to AppFailure stops this compiling
// until the case is added here and to `allAppFailures`.
String _expectedKey(AppFailure failure) => switch (failure) {
  NetworkFailure() => 'failure.network',
  TimeoutFailure() => 'failure.timeout',
  UnauthorizedFailure() => 'failure.unauthorized',
  ForbiddenRegionFailure() => 'failure.forbidden_region',
  RateLimitedFailure() => 'failure.rate_limited',
  ValidationFailure() => 'failure.validation',
  NotFoundFailure() => 'failure.not_found',
  TradeRejectedFailure() => 'failure.insufficient_balance',
  ProRequiredFailure() => 'failure.pro_required',
  RefusedFailure() => 'failure.alert_exists',
  ServerFailure() => 'failure.server',
  IntegrityFailure() => 'failure.integrity',
  UnknownFailure() => 'failure.unknown',
};

void main() {
  group('AppFailure', () {
    test('has exactly thirteen cases, each listed once in allAppFailures', () {
      final types = allAppFailures.map((f) => f.runtimeType).toSet();
      expect(allAppFailures, hasLength(13));
      expect(types, hasLength(13));
    });

    test('every refusal has its own translated message', () {
      for (final refusal in Refusal.values) {
        final failure = RefusedFailure(refusal);
        expect(failure.refusal, refusal);
        expect(failure.messageKey, 'failure.${refusal.code}');
        expect(enUs, contains(failure.messageKey), reason: refusal.code);
      }
      expect(enUs, contains(const ProRequiredFailure().messageKey));
    });

    for (final failure in allAppFailures) {
      test('${failure.runtimeType} defaults to its own message key', () {
        expect(failure.messageKey, _expectedKey(failure));
      });
    }

    test('every default message key is distinct', () {
      final keys = allAppFailures.map((f) => f.messageKey).toSet();
      expect(keys, hasLength(allAppFailures.length));
    });

    test('each trade rejection has its own key and reason', () {
      const cases = <TradeRejectedFailure, (TradeRejection, String)>{
        TradeRejectedFailure.insufficientBalance(): (
          TradeRejection.insufficientBalance,
          'failure.insufficient_balance',
        ),
        TradeRejectedFailure.marketClosed(): (
          TradeRejection.marketClosed,
          'failure.market_closed',
        ),
        TradeRejectedFailure.noLiquidity(): (
          TradeRejection.noLiquidity,
          'failure.no_liquidity',
        ),
      };
      for (final MapEntry(key: failure, value: (reason, key))
          in cases.entries) {
        expect(failure.reason, reason);
        expect(failure.messageKey, key);
      }
    });

    test('a case can carry a more specific message key', () {
      const failure = ValidationFailure(messageKey: 'sign_up.email_invalid');
      expect(failure.messageKey, 'sign_up.email_invalid');
    });
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/network/api_endpoints.dart';

void main() {
  const ticker = 'SAMPLE-CPI-27JAN';

  final paths = <String>[
    ApiEndpoints.otpRequest,
    ApiEndpoints.otpVerify,
    ApiEndpoints.social,
    ApiEndpoints.refresh,
    ApiEndpoints.logout,
    ApiEndpoints.logoutAll,
    ApiEndpoints.me,
    ApiEndpoints.consents,
    ApiEndpoints.eligibilityCheck,
    ApiEndpoints.config,
    ApiEndpoints.markets,
    ApiEndpoints.market(ticker),
    ApiEndpoints.orderbook(ticker),
    ApiEndpoints.candles(ticker),
    ApiEndpoints.practiceOrders,
    ApiEndpoints.practicePortfolio,
    ApiEndpoints.practicePosition(ticker),
    ApiEndpoints.closePracticePosition(ticker),
    ApiEndpoints.practiceActivity,
    ApiEndpoints.alerts,
    ApiEndpoints.devices,
    ApiEndpoints.aiBrief(ticker),
    ApiEndpoints.referrals,
    ApiEndpoints.friendsLeaderboard,
    ApiEndpoints.limits,
  ];

  group('ApiEndpoints', () {
    test('every path is relative to /v1 and carries no host', () {
      for (final path in paths) {
        expect(path, startsWith('/'), reason: path);
        expect(path, isNot(startsWith('//')), reason: path);
        expect(path, isNot(contains('://')), reason: path);
        expect(path, isNot(startsWith('/v1')), reason: path);
        expect(path, isNot(contains('?')), reason: path);
      }
    });

    test('every path is distinct', () {
      expect(paths.toSet(), hasLength(paths.length));
    });

    test('matches the backend contract (build spec section 7)', () {
      expect(ApiEndpoints.otpRequest, '/auth/otp/request');
      expect(ApiEndpoints.otpVerify, '/auth/otp/verify');
      expect(ApiEndpoints.social, '/auth/social');
      expect(ApiEndpoints.refresh, '/auth/refresh');
      expect(ApiEndpoints.logout, '/auth/logout');
      expect(ApiEndpoints.logoutAll, '/auth/logout-all');
      expect(ApiEndpoints.me, '/me');
      expect(ApiEndpoints.consents, '/me/consents');
      expect(ApiEndpoints.eligibilityCheck, '/eligibility/check');
      expect(ApiEndpoints.config, '/config');
      expect(ApiEndpoints.markets, '/markets');
      expect(ApiEndpoints.market(ticker), '/markets/$ticker');
      expect(ApiEndpoints.orderbook(ticker), '/markets/$ticker/orderbook');
      expect(ApiEndpoints.candles(ticker), '/markets/$ticker/candles');
      expect(ApiEndpoints.practiceOrders, '/practice/orders');
      expect(ApiEndpoints.practicePortfolio, '/practice/portfolio');
      expect(
        ApiEndpoints.practicePosition(ticker),
        '/practice/positions/$ticker',
      );
      expect(
        ApiEndpoints.closePracticePosition(ticker),
        '/practice/positions/$ticker/close',
      );
      expect(ApiEndpoints.practiceActivity, '/practice/activity');
      expect(ApiEndpoints.alerts, '/alerts');
      expect(ApiEndpoints.devices, '/devices');
      expect(ApiEndpoints.aiBrief(ticker), '/ai-brief/$ticker');
      expect(ApiEndpoints.referrals, '/referrals');
      expect(ApiEndpoints.friendsLeaderboard, '/leaderboard/friends');
      expect(ApiEndpoints.limits, '/limits');
    });

    test('parameterised paths encode the ticker', () {
      const hostile = '../me?x=1 #/';
      const encoded = '..%2Fme%3Fx%3D1%20%23%2F';
      expect(ApiEndpoints.market(hostile), '/markets/$encoded');
      expect(ApiEndpoints.orderbook(hostile), '/markets/$encoded/orderbook');
      expect(ApiEndpoints.candles(hostile), '/markets/$encoded/candles');
      expect(
        ApiEndpoints.practicePosition(hostile),
        '/practice/positions/$encoded',
      );
      expect(
        ApiEndpoints.closePracticePosition(hostile),
        '/practice/positions/$encoded/close',
      );
      expect(ApiEndpoints.aiBrief(hostile), '/ai-brief/$encoded');
    });
  });
}

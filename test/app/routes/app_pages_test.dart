import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/middlewares/eligibility_middleware.dart';
import 'package:foresight/app/middlewares/feature_flag_middleware.dart';
import 'package:foresight/app/middlewares/screen_protection_middleware.dart';
import 'package:foresight/app/routes/app_pages.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/app/translations/en_us.dart';
import 'package:foresight/core/config/feature_flags.dart';
import 'package:foresight/modules/account_deletion/account_deletion_binding.dart';
import 'package:foresight/modules/account_deletion/account_deletion_view.dart';
import 'package:foresight/modules/activity/activity_binding.dart';
import 'package:foresight/modules/activity/activity_view.dart';
import 'package:foresight/modules/age_risk/age_risk_binding.dart';
import 'package:foresight/modules/age_risk/age_risk_view.dart';
import 'package:foresight/modules/ai_brief/ai_brief_binding.dart';
import 'package:foresight/modules/ai_brief/ai_brief_view.dart';
import 'package:foresight/modules/alerts/alerts_binding.dart';
import 'package:foresight/modules/alerts/alerts_view.dart';
import 'package:foresight/modules/home/home_binding.dart';
import 'package:foresight/modules/home/home_view.dart';
import 'package:foresight/modules/launch/launch_binding.dart';
import 'package:foresight/modules/launch/launch_view.dart';
import 'package:foresight/modules/limits/limits_binding.dart';
import 'package:foresight/modules/limits/limits_view.dart';
import 'package:foresight/modules/market_alerts/market_alerts_binding.dart';
import 'package:foresight/modules/market_alerts/market_alerts_view.dart';
import 'package:foresight/modules/market_detail/market_detail_binding.dart';
import 'package:foresight/modules/market_detail/market_detail_view.dart';
import 'package:foresight/modules/markets/markets_binding.dart';
import 'package:foresight/modules/markets/markets_view.dart';
import 'package:foresight/modules/not_found/not_found_binding.dart';
import 'package:foresight/modules/not_found/not_found_view.dart';
import 'package:foresight/modules/order_result/order_result_binding.dart';
import 'package:foresight/modules/order_result/order_result_view.dart';
import 'package:foresight/modules/otp/otp_binding.dart';
import 'package:foresight/modules/otp/otp_view.dart';
import 'package:foresight/modules/payout/payout_binding.dart';
import 'package:foresight/modules/payout/payout_view.dart';
import 'package:foresight/modules/placeholder/sprint_placeholder_view.dart';
import 'package:foresight/modules/portfolio/portfolio_binding.dart';
import 'package:foresight/modules/portfolio/portfolio_view.dart';
import 'package:foresight/modules/position/position_binding.dart';
import 'package:foresight/modules/position/position_view.dart';
import 'package:foresight/modules/pro/pro_binding.dart';
import 'package:foresight/modules/pro/pro_view.dart';
import 'package:foresight/modules/profile/profile_binding.dart';
import 'package:foresight/modules/profile/profile_view.dart';
import 'package:foresight/modules/real_money/deposit/deposit_binding.dart';
import 'package:foresight/modules/real_money/deposit/deposit_view.dart';
import 'package:foresight/modules/real_money/eligibility_gate/eligibility_gate_binding.dart';
import 'package:foresight/modules/real_money/eligibility_gate/eligibility_gate_view.dart';
import 'package:foresight/modules/real_money/kyc/kyc_binding.dart';
import 'package:foresight/modules/real_money/kyc/kyc_view.dart';
import 'package:foresight/modules/real_money/withdraw/withdraw_binding.dart';
import 'package:foresight/modules/real_money/withdraw/withdraw_view.dart';
import 'package:foresight/modules/referral/referral_binding.dart';
import 'package:foresight/modules/referral/referral_view.dart';
import 'package:foresight/modules/region_check/region_check_binding.dart';
import 'package:foresight/modules/region_check/region_check_view.dart';
import 'package:foresight/modules/sign_up/sign_up_binding.dart';
import 'package:foresight/modules/sign_up/sign_up_view.dart';
import 'package:foresight/modules/trade_sheet/trade_sheet_binding.dart';
import 'package:foresight/modules/trade_sheet/trade_sheet_view.dart';
import 'package:foresight/modules/welcome/welcome_binding.dart';
import 'package:foresight/modules/welcome/welcome_view.dart';
import 'package:get/get.dart';

import 'route_table.dart';

/// Every `static const name = '/path';` in the Routes class, read from the
/// source so a new constant cannot be forgotten here.
Map<String, String> _routesConstants() {
  final source = File('lib/app/routes/app_routes.dart').readAsStringSync();
  return <String, String>{
    for (final match in RegExp(
      r"static const (?:String )?(\w+) =\s*'([^']*)';",
    ).allMatches(source))
      match.group(1)!: match.group(2)!,
  };
}

/// The redirecting middlewares; ScreenProtectionMiddleware never redirects.
List<Type> _guardsInRunOrder(GetPage<dynamic> page) {
  final middlewares = <GetMiddleware>[...?page.middlewares]
    ..sort((a, b) => (a.priority ?? 0).compareTo(b.priority ?? 0));
  return [
    for (final middleware in middlewares)
      if (middleware is! ScreenProtectionMiddleware) middleware.runtimeType,
  ];
}

// The real screens so far, with their bindings.
final _screens = <String, (Type, Type)>{
  Routes.launch: (LaunchView, LaunchBinding),
  Routes.welcome: (WelcomeView, WelcomeBinding),
  Routes.signUp: (SignUpView, SignUpBinding),
  Routes.otp: (OtpView, OtpBinding),
  Routes.regionCheck: (RegionCheckView, RegionCheckBinding),
  Routes.ageRisk: (AgeRiskView, AgeRiskBinding),
  Routes.home: (HomeView, HomeBinding),
  Routes.markets: (MarketsView, MarketsBinding),
  Routes.marketDetail: (MarketDetailView, MarketDetailBinding),
  Routes.tradeSheet: (TradeSheetView, TradeSheetBinding),
  Routes.orderResult: (OrderResultView, OrderResultBinding),
  Routes.portfolio: (PortfolioView, PortfolioBinding),
  Routes.position: (PositionView, PositionBinding),
  Routes.payout: (PayoutView, PayoutBinding),
  Routes.activity: (ActivityView, ActivityBinding),
  Routes.accountDeletion: (AccountDeletionView, AccountDeletionBinding),
  Routes.aiBrief: (AiBriefView, AiBriefBinding),
  Routes.marketAlerts: (MarketAlertsView, MarketAlertsBinding),
  Routes.alerts: (AlertsView, AlertsBinding),
  Routes.pro: (ProView, ProBinding),
  Routes.referral: (ReferralView, ReferralBinding),
  Routes.profile: (ProfileView, ProfileBinding),
  Routes.limits: (LimitsView, LimitsBinding),
  Routes.realMoney: (EligibilityGateView, EligibilityGateBinding),
  Routes.realMoneyVerify: (KycView, KycBinding),
  Routes.realMoneyDeposit: (DepositView, DepositBinding),
  Routes.realMoneyWithdraw: (WithdrawView, WithdrawBinding),
};

// The sprint that replaces each placeholder with the real screen.
const _sprints = <String, int>{Routes.realMoneyOrder: 6};

void main() {
  tearDown(Get.reset);

  group('Routes', () {
    test('the test reads every constant from the source', () {
      final constants = _routesConstants();

      expect(constants, hasLength(29));
      expect(constants['home'], Routes.home);
      expect(constants['notFound'], Routes.notFound);
      expect(constants.values.toSet(), hasLength(constants.length));
    });

    test('every constant is in the expected route table, and nothing else', () {
      expect(expectedGuards.keys.toSet(), _routesConstants().values.toSet());
    });
  });

  group('AppPages.buildPages', () {
    test('every Routes constant except notFound has exactly one page with '
        'the guards from the spec table', () {
      final pages = AppPages.buildPages();

      for (final MapEntry(key: constant, value: route)
          in _routesConstants().entries) {
        if (route == Routes.notFound) continue;
        final matches = pages.where((page) => page.name == route).toList();

        expect(matches, hasLength(1), reason: 'Routes.$constant');
        expect(
          _guardsInRunOrder(matches.single),
          expectedGuards[route],
          reason: 'Routes.$constant',
        );
      }
    });

    test('registers the not-found page once, without guards', () {
      final matches = AppPages.buildPages()
          .where((page) => page.name == Routes.notFound)
          .toList();

      expect(matches, hasLength(1));
      expect(matches.single.middlewares, isNull);
    });

    test('has no page outside Routes and no duplicate', () {
      final names = [for (final page in AppPages.buildPages()) page.name];

      expect(names.toSet(), hasLength(names.length));
      expect(names.toSet(), _routesConstants().values.toSet());
    });

    test("has no page named '/', which would swallow unknown routes", () {
      for (final page in AppPages.buildPages()) {
        expect(page.name, isNot('/'));
        expect(page.name, startsWith('/'));
      }
    });

    test('gives every guarded page its own growable middleware list', () {
      final first = AppPages.buildPages();
      final second = AppPages.buildPages();
      final lists = [
        for (final page in [...first, ...second]) ?page.middlewares,
      ];

      expect(lists, isNotEmpty);
      for (var i = 0; i < lists.length; i++) {
        // GetX sorts the list in place on every navigation.
        expect(
          () => lists[i]
            ..sort((a, b) => (a.priority ?? 0).compareTo(b.priority ?? 0))
            ..add(GetMiddleware())
            ..removeLast(),
          returnsNormally,
        );
        for (var j = i + 1; j < lists.length; j++) {
          expect(identical(lists[i], lists[j]), isFalse);
        }
      }
    });

    test('leaves middlewares null on unguarded pages', () {
      for (final page in AppPages.buildPages()) {
        if (expectedGuards[page.name]!.isEmpty) {
          expect(page.middlewares, isNull, reason: page.name);
        }
      }
    });

    test('never gives two guards of one page the same priority', () {
      for (final page in AppPages.buildPages()) {
        final priorities = [
          for (final middleware in page.middlewares ?? <GetMiddleware>[])
            middleware.priority,
        ];

        expect(priorities, everyElement(isNotNull), reason: page.name);
        expect(
          priorities.toSet(),
          hasLength(priorities.length),
          reason: page.name,
        );
      }
    });

    test('blocks screenshots on exactly the trade sheet, profile, account '
        'deletion and the Phase 2 money screens (build spec section 9)', () {
      final protected = <String>[
        for (final page in AppPages.buildPages())
          for (final middleware in page.middlewares ?? <GetMiddleware>[])
            if (middleware is ScreenProtectionMiddleware) page.name,
      ];

      expect(
        protected,
        unorderedEquals(<String>[
          Routes.tradeSheet,
          Routes.profile,
          Routes.accountDeletion,
          Routes.realMoneyVerify,
          Routes.realMoneyDeposit,
          Routes.realMoneyWithdraw,
          Routes.realMoneyOrder,
        ]),
      );
    });

    test('puts exactly the Phase 2 routes behind the realMoneyTrading flag '
        'and the eligibility check', () {
      final flagged = <String>[];
      final checked = <String>[];
      for (final page in AppPages.buildPages()) {
        for (final middleware in page.middlewares ?? <GetMiddleware>[]) {
          if (middleware is FeatureFlagMiddleware) {
            expect(
              middleware.feature,
              Feature.realMoneyTrading,
              reason: page.name,
            );
            flagged.add(page.name);
          }
          if (middleware is EligibilityMiddleware) checked.add(page.name);
        }
      }

      expect(flagged, unorderedEquals(phase2Routes));
      expect(checked, unorderedEquals(phase2Routes));
    });

    test('every route is either a real screen or a placeholder', () {
      expect(<String>{
        ..._screens.keys,
        ..._sprints.keys,
        Routes.notFound,
      }, _routesConstants().values.toSet());
      expect(
        _screens.keys.toSet().intersection(_sprints.keys.toSet()),
        isEmpty,
      );
    });

    test('the real screens have their own bindings', () {
      for (final page in AppPages.buildPages()) {
        final screen = _screens[page.name];
        if (screen == null) continue;
        final (view, binding) = screen;

        expect(page.page().runtimeType, view, reason: page.name);
        expect(page.binding.runtimeType, binding, reason: page.name);
      }
    });

    test('shows a placeholder titled after the route until its sprint', () {
      final pages = AppPages.buildPages();
      final titleKeys = <String>{};
      for (final page in pages) {
        if (!_sprints.containsKey(page.name)) continue;
        final view = page.page();

        expect(view, isA<SprintPlaceholderView>(), reason: page.name);
        view as SprintPlaceholderView;
        expect(view.sprint, _sprints[page.name], reason: page.name);
        expect(view.titleKey, endsWith('.title'), reason: page.name);
        expect(enUs, contains(view.titleKey), reason: page.name);
        titleKeys.add(view.titleKey);
      }
      // One title per route: no copy-pasted key.
      expect(titleKeys, hasLength(_sprints.length));
    });
  });

  group('AppPages.notFound', () {
    test('is the guard-free not-found screen with its binding', () {
      final page = AppPages.notFound();

      expect(page.name, Routes.notFound);
      // GetX never runs redirect() for the unknownRoute page.
      expect(page.middlewares, isNull);
      expect(page.binding, isA<NotFoundBinding>());
      expect(page.page(), isA<NotFoundView>());
    });

    test('returns a new page on every call', () {
      expect(identical(AppPages.notFound(), AppPages.notFound()), isFalse);
    });
  });
}

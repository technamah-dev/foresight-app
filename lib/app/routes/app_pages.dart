import 'package:foresight/app/middlewares/auth_middleware.dart';
import 'package:foresight/app/middlewares/onboarding_middleware.dart';
import 'package:foresight/app/middlewares/pro_middleware.dart';
import 'package:foresight/app/middlewares/screen_protection_middleware.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/modules/not_found/not_found_binding.dart';
import 'package:foresight/modules/not_found/not_found_view.dart';
import 'package:foresight/modules/placeholder/sprint_placeholder_view.dart';
import 'package:get/get.dart';

/// The route table.
///
/// GetX has no redirect-loop protection (a loop freezes the app), so every
/// redirect target must pass the guards that sent the user there:
/// Welcome and not-found carry no guard, Age and risk only the auth guard,
/// Home and the Pro paywall only the auth and onboarding guards.
/// `test/app/routes/redirect_walk_test.dart` enforces this.
abstract final class AppPages {
  /// A function, not a constant: GetX sorts each `middlewares` list in place,
  /// so every app (and every test) needs its own growable lists.
  static List<GetPage<dynamic>> buildPages() => <GetPage<dynamic>>[
    // No page is named '/': it would swallow every unknown route.
    _page(Routes.welcome, 'welcome.title', 2),
    _page(Routes.signUp, 'sign_up.title', 2),
    _page(Routes.otp, 'otp.title', 2),
    _page(Routes.regionCheck, 'region_check.title', 2, _signedIn()),
    _page(Routes.ageRisk, 'age_risk.title', 2, _signedIn()),
    _page(Routes.home, 'home.title', 3, _onboarded()),
    _page(Routes.markets, 'markets.title', 3, _onboarded()),
    _page(Routes.marketDetail, 'market_detail.title', 3, _onboarded()),
    _page(
      Routes.tradeSheet,
      'trade_sheet.title',
      4,
      _noScreenshots(_onboarded()),
    ),
    _page(Routes.aiBrief, 'ai_brief.title', 5, _pro()),
    _page(Routes.orderResult, 'order_result.title', 4, _onboarded()),
    _page(Routes.portfolio, 'portfolio.title', 4, _onboarded()),
    _page(Routes.position, 'position.title', 4, _onboarded()),
    _page(Routes.payout, 'payout.title', 4, _onboarded()),
    _page(Routes.activity, 'activity.title', 4, _onboarded()),
    _page(Routes.alerts, 'alerts.title', 5, _onboarded()),
    _page(Routes.pro, 'pro.title', 5, _onboarded()),
    _page(Routes.referral, 'referral.title', 5, _onboarded()),
    _page(Routes.profile, 'profile.title', 5, _noScreenshots(_onboarded())),
    _page(Routes.limits, 'limits.title', 5, _onboarded()),
    _page(
      Routes.accountDeletion,
      'account_deletion.title',
      2,
      _noScreenshots(_signedIn()),
    ),
    notFound(),
    // TODO(sprint-6): Phase 2 routes, behind FeatureFlagMiddleware and
    // EligibilityMiddleware; KYC, deposit and withdraw also behind
    // ScreenProtectionMiddleware.
  ];

  /// Also the `unknownRoute`. Guard-free on purpose: GetX never runs the
  /// redirect of an unknown-route page.
  static GetPage<dynamic> notFound() => GetPage<dynamic>(
    name: Routes.notFound,
    page: () => const NotFoundView(),
    binding: NotFoundBinding(),
  );

  static List<GetMiddleware> _signedIn() => <GetMiddleware>[AuthMiddleware()];

  static List<GetMiddleware> _onboarded() => <GetMiddleware>[
    AuthMiddleware(),
    OnboardingMiddleware(),
  ];

  /// Build spec section 9: trade confirmation, personal data and account
  /// deletion never appear in screenshots, recordings or the app switcher.
  static List<GetMiddleware> _noScreenshots(List<GetMiddleware> guards) =>
      <GetMiddleware>[...guards, ScreenProtectionMiddleware()];

  static List<GetMiddleware> _pro() => <GetMiddleware>[
    AuthMiddleware(),
    OnboardingMiddleware(),
    ProMiddleware(),
  ];

  // Arguments: route, title key, the sprint that builds the real screen, and
  // the guards. `middlewares` stays null for an unguarded page: GetX accepts
  // that, but not a const list.
  static GetPage<dynamic> _page(
    String name,
    String titleKey,
    int sprint, [
    List<GetMiddleware>? middlewares,
  ]) => GetPage<dynamic>(
    name: name,
    page: () => SprintPlaceholderView(titleKey: titleKey, sprint: sprint),
    middlewares: middlewares,
  );
}

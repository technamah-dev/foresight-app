import 'package:foresight/app/middlewares/auth_middleware.dart';
import 'package:foresight/app/middlewares/onboarding_middleware.dart';
import 'package:foresight/app/middlewares/pro_middleware.dart';
import 'package:foresight/app/middlewares/screen_protection_middleware.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/modules/account_deletion/account_deletion_binding.dart';
import 'package:foresight/modules/account_deletion/account_deletion_view.dart';
import 'package:foresight/modules/activity/activity_binding.dart';
import 'package:foresight/modules/activity/activity_view.dart';
import 'package:foresight/modules/age_risk/age_risk_binding.dart';
import 'package:foresight/modules/age_risk/age_risk_view.dart';
import 'package:foresight/modules/home/home_binding.dart';
import 'package:foresight/modules/home/home_view.dart';
import 'package:foresight/modules/launch/launch_binding.dart';
import 'package:foresight/modules/launch/launch_view.dart';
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
import 'package:foresight/modules/region_check/region_check_binding.dart';
import 'package:foresight/modules/region_check/region_check_view.dart';
import 'package:foresight/modules/sign_up/sign_up_binding.dart';
import 'package:foresight/modules/sign_up/sign_up_view.dart';
import 'package:foresight/modules/trade_sheet/trade_sheet_binding.dart';
import 'package:foresight/modules/trade_sheet/trade_sheet_view.dart';
import 'package:foresight/modules/welcome/welcome_binding.dart';
import 'package:foresight/modules/welcome/welcome_view.dart';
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
    GetPage<dynamic>(
      name: Routes.launch,
      page: () => const LaunchView(),
      binding: LaunchBinding(),
    ),
    GetPage<dynamic>(
      name: Routes.welcome,
      page: () => const WelcomeView(),
      binding: WelcomeBinding(),
    ),
    GetPage<dynamic>(
      name: Routes.signUp,
      page: () => const SignUpView(),
      binding: SignUpBinding(),
    ),
    GetPage<dynamic>(
      name: Routes.otp,
      page: () => const OtpView(),
      binding: OtpBinding(),
    ),
    GetPage<dynamic>(
      name: Routes.regionCheck,
      page: () => const RegionCheckView(),
      binding: RegionCheckBinding(),
      middlewares: _signedIn(),
    ),
    GetPage<dynamic>(
      name: Routes.ageRisk,
      page: () => const AgeRiskView(),
      binding: AgeRiskBinding(),
      middlewares: _signedIn(),
    ),
    GetPage<dynamic>(
      name: Routes.home,
      page: () => const HomeView(),
      binding: HomeBinding(),
      middlewares: _onboarded(),
    ),
    GetPage<dynamic>(
      name: Routes.markets,
      page: () => const MarketsView(),
      binding: MarketsBinding(),
      middlewares: _onboarded(),
    ),
    GetPage<dynamic>(
      name: Routes.marketDetail,
      page: () => const MarketDetailView(),
      binding: MarketDetailBinding(),
      middlewares: _onboarded(),
    ),
    GetPage<dynamic>(
      name: Routes.tradeSheet,
      page: () => const TradeSheetView(),
      binding: TradeSheetBinding(),
      middlewares: _noScreenshots(_onboarded()),
    ),
    _page(Routes.aiBrief, 'ai_brief.title', 5, _pro()),
    _page(Routes.marketAlerts, 'market_alerts.title', 5, _onboarded()),
    GetPage<dynamic>(
      name: Routes.orderResult,
      page: () => const OrderResultView(),
      binding: OrderResultBinding(),
      middlewares: _onboarded(),
    ),
    GetPage<dynamic>(
      name: Routes.portfolio,
      page: () => const PortfolioView(),
      binding: PortfolioBinding(),
      middlewares: _onboarded(),
    ),
    GetPage<dynamic>(
      name: Routes.position,
      page: () => const PositionView(),
      binding: PositionBinding(),
      middlewares: _onboarded(),
    ),
    GetPage<dynamic>(
      name: Routes.payout,
      page: () => const PayoutView(),
      binding: PayoutBinding(),
      middlewares: _onboarded(),
    ),
    GetPage<dynamic>(
      name: Routes.activity,
      page: () => const ActivityView(),
      binding: ActivityBinding(),
      middlewares: _onboarded(),
    ),
    _page(Routes.alerts, 'alerts.title', 5, _onboarded()),
    _page(Routes.pro, 'pro.title', 5, _onboarded()),
    _page(Routes.referral, 'referral.title', 5, _onboarded()),
    _page(Routes.profile, 'profile.title', 5, _noScreenshots(_onboarded())),
    _page(Routes.limits, 'limits.title', 5, _onboarded()),
    GetPage<dynamic>(
      name: Routes.accountDeletion,
      page: () => const AccountDeletionView(),
      binding: AccountDeletionBinding(),
      middlewares: _noScreenshots(_signedIn()),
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

import 'package:foresight/app/middlewares/auth_middleware.dart';
import 'package:foresight/app/middlewares/onboarding_middleware.dart';
import 'package:foresight/app/middlewares/pro_middleware.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:get/get.dart';

import '../../helpers/fake_session_service.dart';

/// The route table the product asks for: each route and its guards, in the
/// order they run. Written out by hand so the tests do not derive what they
/// expect from the code they check.
const Map<String, List<Type>> expectedGuards = <String, List<Type>>{
  Routes.launch: [],
  Routes.welcome: [],
  Routes.signUp: [],
  Routes.otp: [],
  Routes.regionCheck: [AuthMiddleware],
  Routes.ageRisk: [AuthMiddleware],
  Routes.home: [AuthMiddleware, OnboardingMiddleware],
  Routes.markets: [AuthMiddleware, OnboardingMiddleware],
  Routes.marketDetail: [AuthMiddleware, OnboardingMiddleware],
  Routes.tradeSheet: [AuthMiddleware, OnboardingMiddleware],
  Routes.aiBrief: [AuthMiddleware, OnboardingMiddleware, ProMiddleware],
  Routes.marketAlerts: [AuthMiddleware, OnboardingMiddleware],
  Routes.orderResult: [AuthMiddleware, OnboardingMiddleware],
  Routes.portfolio: [AuthMiddleware, OnboardingMiddleware],
  Routes.position: [AuthMiddleware, OnboardingMiddleware],
  Routes.payout: [AuthMiddleware, OnboardingMiddleware],
  Routes.activity: [AuthMiddleware, OnboardingMiddleware],
  Routes.alerts: [AuthMiddleware, OnboardingMiddleware],
  Routes.pro: [AuthMiddleware, OnboardingMiddleware],
  Routes.referral: [AuthMiddleware, OnboardingMiddleware],
  Routes.profile: [AuthMiddleware, OnboardingMiddleware],
  Routes.limits: [AuthMiddleware, OnboardingMiddleware],
  Routes.accountDeletion: [AuthMiddleware],
  Routes.notFound: [],
};

/// Where a user in [session] must end up when opening [route], according to
/// the middleware rules in the build spec.
String expectedLanding(String route, FakeSessionService session) {
  final guards = expectedGuards[route]!;
  if (guards.contains(AuthMiddleware) && !session.isAuthenticated) {
    return Routes.welcome;
  }
  if (guards.contains(OnboardingMiddleware) &&
      !session.hasAcceptedCurrentDisclosures) {
    return Routes.ageRisk;
  }
  if (guards.contains(ProMiddleware) && !session.isPro) return Routes.pro;
  return route;
}

/// All 16 combinations of the four session booleans.
List<FakeSessionService> allSessionStates() => <FakeSessionService>[
  for (final authenticated in [false, true])
    for (final disclosures in [false, true])
      for (final eligible in [false, true])
        for (final pro in [false, true])
          FakeSessionService(
            isAuthenticated: authenticated,
            hasAcceptedCurrentDisclosures: disclosures,
            isRealMoneyEligible: eligible,
            isPro: pro,
          ),
];

String describeSession(FakeSessionService session) =>
    'authenticated=${session.isAuthenticated} '
    'disclosures=${session.hasAcceptedCurrentDisclosures} '
    'realMoneyEligible=${session.isRealMoneyEligible} '
    'pro=${session.isPro}';

/// Makes [session] the one the page table's middlewares find.
void useSession(FakeSessionService target, FakeSessionService session) {
  target
    ..isAuthenticated = session.isAuthenticated
    ..hasAcceptedCurrentDisclosures = session.hasAcceptedCurrentDisclosures
    ..isRealMoneyEligible = session.isRealMoneyEligible
    ..isPro = session.isPro;
}

class RedirectWalkException implements Exception {
  const RedirectWalkException(this.message);

  final String message;

  @override
  String toString() => 'RedirectWalkException: $message';
}

/// Follows redirects the way GetX 4.7.3 does (`PageRedirect.needRecheck` and
/// `MiddlewareRunner.runRedirect`): the page's middlewares run in ascending
/// priority, the first redirect wins, then the target's own middlewares run.
/// GetX has no loop protection, so this walk has: it throws a
/// [RedirectWalkException] when a route comes up twice or the walk exceeds
/// [maxHops].
///
/// Returns every route visited, starting with [start]. The last one is where
/// the user lands. A redirect to a name with no page lands on
/// [Routes.notFound], as `unknownRoute` does.
List<String> walkRedirects(
  List<GetPage<dynamic>> pages,
  String start, {
  int? maxHops,
}) {
  final limit = maxHops ?? pages.length;
  final visited = <String>[start];
  var current = start;
  while (true) {
    final page = pages.firstWhereOrNull((page) => page.name == current);
    if (page == null) {
      visited.last = Routes.notFound;
      return visited;
    }
    final middlewares = <GetMiddleware>[...?page.middlewares]
      ..sort((a, b) => (a.priority ?? 0).compareTo(b.priority ?? 0));
    String? target;
    for (final middleware in middlewares) {
      target = middleware.redirect(current)?.name;
      if (target != null) break;
    }
    if (target == null) return visited;
    if (visited.contains(target)) {
      throw RedirectWalkException(
        'Redirect loop: ${[...visited, target].join(' -> ')}',
      );
    }
    if (visited.length > limit) {
      throw RedirectWalkException(
        'More than $limit redirects: ${visited.join(' -> ')}',
      );
    }
    visited.add(target);
    current = target;
  }
}

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/routes/app_pages.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/core/config/feature_flags.dart';
import 'package:foresight/core/config/flavor.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:get/get.dart';

import '../../helpers/fake_session_service.dart';
import 'route_table.dart';

class _RedirectTo extends GetMiddleware {
  _RedirectTo(this.target);

  final String target;

  @override
  RouteSettings? redirect(String? route) => RouteSettings(name: target);
}

GetPage<dynamic> _page(String name, [String? redirectTo]) => GetPage<dynamic>(
  name: name,
  page: SizedBox.new,
  middlewares: redirectTo == null
      ? null
      : <GetMiddleware>[_RedirectTo(redirectTo)],
);

void main() {
  late FakeSessionService session;
  late FeatureFlagService flags;
  late List<GetPage<dynamic>> pages;

  setUp(() {
    // The real page table and the real middlewares, which find their
    // services the way they do in the app.
    session = FakeSessionService();
    // A build that allows real money, so the server's flag decides.
    flags = FeatureFlagService(
      flavor: Flavor.dev,
      realMoneyAllowedByBuild: true,
    );
    Get
      ..put<SessionService>(session)
      ..put<FeatureFlagService>(flags);
    pages = AppPages.buildPages();
  });

  tearDown(Get.reset);

  group('the redirect walk itself', () {
    test('follows a chain to the page that lets the user stay', () {
      final chain = [_page('/a', '/b'), _page('/b', '/c'), _page('/c')];

      expect(walkRedirects(chain, '/a'), ['/a', '/b', '/c']);
      expect(walkRedirects(chain, '/c'), ['/c']);
    });

    test('lands on not-found when a redirect has no page', () {
      expect(walkRedirects([_page('/a', '/gone')], '/a'), [
        '/a',
        Routes.notFound,
      ]);
    });

    test('reports a loop instead of spinning like GetX does', () {
      final loop = [_page('/a', '/b'), _page('/b', '/a')];

      expect(
        () => walkRedirects(loop, '/a'),
        throwsA(isA<RedirectWalkException>()),
      );
      expect(
        () => walkRedirects([_page('/a', '/a')], '/a'),
        throwsA(isA<RedirectWalkException>()),
      );
    });

    test('reports a chain longer than the hop limit', () {
      final chain = [_page('/a', '/b'), _page('/b', '/c'), _page('/c')];

      expect(
        () => walkRedirects(chain, '/a', maxHops: 1),
        throwsA(isA<RedirectWalkException>()),
      );
    });
  });

  group('redirects over the real page table', () {
    // Auth, then onboarding, then Pro: no legitimate chain is longer.
    const maxHops = 3;

    test('never loop: every route settles within $maxHops hops for all 16 '
        'session states', () {
      final states = allSessionStates();
      expect(states, hasLength(16));

      for (final state in states) {
        useSession(session, state);
        for (final page in pages) {
          final reason = '${page.name} with ${describeSession(state)}';
          final List<String> visited;
          try {
            visited = walkRedirects(pages, page.name, maxHops: maxHops);
          } on RedirectWalkException catch (error) {
            fail('$reason: ${error.message}');
          }

          expect(visited.toSet(), hasLength(visited.length), reason: reason);
          // The landing page lets this user stay.
          expect(walkRedirects(pages, visited.last), [
            visited.last,
          ], reason: reason);
        }
      }
    });

    test('every route lands where the middleware rules say, for all 16 '
        'session states', () {
      for (final state in allSessionStates()) {
        useSession(session, state);
        for (final page in pages) {
          expect(
            walkRedirects(pages, page.name).last,
            expectedLanding(page.name, state),
            reason: '${page.name} with ${describeSession(state)}',
          );
        }
      }
    });

    test('with the realMoneyTrading flag on, every route lands where the '
        'rules say, for all 16 session states', () {
      flags.remote = const FeatureFlags(realMoneyTrading: true);
      for (final state in allSessionStates()) {
        useSession(session, state);
        for (final page in pages) {
          expect(
            walkRedirects(pages, page.name).last,
            expectedLanding(page.name, state, realMoneyOn: true),
            reason: '${page.name} with ${describeSession(state)}',
          );
        }
      }
    });
  });

  test('Routes.launch, the initial route, never redirects: its view model '
      'decides, for all 16 session states', () {
    for (final state in allSessionStates()) {
      useSession(session, state);

      expect(walkRedirects(pages, Routes.launch), <String>[Routes.launch]);
    }
  });

  group('where Routes.home lands (a deep link, or after onboarding)', () {
    // authenticated, disclosures accepted, real-money eligible, Pro -> landing.
    // Eligibility and Pro never matter for Home.
    const landings = <(bool, bool, bool, bool, String)>[
      (false, false, false, false, Routes.welcome),
      (false, false, false, true, Routes.welcome),
      (false, false, true, false, Routes.welcome),
      (false, false, true, true, Routes.welcome),
      (false, true, false, false, Routes.welcome),
      (false, true, false, true, Routes.welcome),
      (false, true, true, false, Routes.welcome),
      (false, true, true, true, Routes.welcome),
      (true, false, false, false, Routes.ageRisk),
      (true, false, false, true, Routes.ageRisk),
      (true, false, true, false, Routes.ageRisk),
      (true, false, true, true, Routes.ageRisk),
      (true, true, false, false, Routes.home),
      (true, true, false, true, Routes.home),
      (true, true, true, false, Routes.home),
      (true, true, true, true, Routes.home),
    ];

    test('the table covers all 16 session states', () {
      expect({
        for (final (a, d, e, p, _) in landings) (a, d, e, p),
      }, hasLength(16));
    });

    for (final (authenticated, disclosures, eligible, pro, landing)
        in landings) {
      test('authenticated=$authenticated disclosures=$disclosures '
          'realMoneyEligible=$eligible pro=$pro -> $landing', () {
        session
          ..isAuthenticated = authenticated
          ..hasAcceptedCurrentDisclosures = disclosures
          ..isRealMoneyEligible = eligible
          ..isPro = pro;

        expect(walkRedirects(pages, Routes.home).last, landing);
      });
    }
  });

  group('where Routes.aiBrief lands', () {
    test('signed out -> Welcome, even with a Pro entitlement', () {
      session.isPro = true;

      expect(walkRedirects(pages, Routes.aiBrief), [
        Routes.aiBrief,
        Routes.welcome,
      ]);
    });

    test('signed in without disclosures -> Age and risk', () {
      session
        ..isAuthenticated = true
        ..isPro = true;

      expect(walkRedirects(pages, Routes.aiBrief).last, Routes.ageRisk);
    });

    test('onboarded without Pro -> the Pro paywall', () {
      session
        ..isAuthenticated = true
        ..hasAcceptedCurrentDisclosures = true;

      expect(walkRedirects(pages, Routes.aiBrief), [
        Routes.aiBrief,
        Routes.pro,
      ]);
    });

    test('onboarded with Pro -> the AI brief', () {
      session
        ..isAuthenticated = true
        ..hasAcceptedCurrentDisclosures = true
        ..isPro = true;

      expect(walkRedirects(pages, Routes.aiBrief), [Routes.aiBrief]);
    });
  });
}

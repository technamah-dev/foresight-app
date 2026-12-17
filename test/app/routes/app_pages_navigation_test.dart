import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/routes/app_pages.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/app/theme/app_theme.dart';
import 'package:foresight/app/translations/app_translations.dart';
import 'package:foresight/core/config/feature_flags.dart';
import 'package:foresight/core/config/flavor.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:foresight/modules/home/home_view.dart';
import 'package:foresight/modules/home/home_view_model.dart';
import 'package:foresight/modules/market_detail/market_detail_view_model.dart';
import 'package:get/get.dart';

import '../../helpers/fake_session_service.dart';
import '../../helpers/test_initial_binding.dart';
import 'route_table.dart';

const _ticker = 'TEST-TICKER';

String _concrete(String route) => route.replaceAll(':ticker', _ticker);

void main() {
  late FakeSessionService session;
  late FeatureFlagService featureFlags;

  // GetX spins forever on a redirect loop, which would hang this file
  // instead of failing it. Prove there is none before any real navigation.
  setUpAll(() {
    final probe = FakeSessionService();
    Get
      ..put<SessionService>(probe)
      ..put<FeatureFlagService>(FeatureFlagService(flavor: Flavor.dev));
    final pages = AppPages.buildPages();
    for (final state in allSessionStates()) {
      useSession(probe, state);
      for (final page in pages) {
        walkRedirects(pages, page.name);
      }
    }
    Get.reset();
  });

  setUp(() {
    session = FakeSessionService();
    featureFlags = FeatureFlagService(
      flavor: Flavor.dev,
      realMoneyAllowedByBuild: true,
    );
  });

  tearDown(Get.reset);

  Future<void> boot(
    WidgetTester tester, {
    String initialRoute = Routes.home,
  }) async {
    await tester.pumpWidget(
      GetMaterialApp(
        theme: AppTheme.light,
        translations: AppTranslations(),
        locale: AppTranslations.locale,
        fallbackLocale: AppTranslations.fallbackLocale,
        initialBinding: TestInitialBinding(
          session: session,
          featureFlags: featureFlags,
        ),
        initialRoute: initialRoute,
        getPages: AppPages.buildPages(),
        unknownRoute: AppPages.notFound(),
        defaultTransition: Transition.noTransition,
        transitionDuration: Duration.zero,
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> open(WidgetTester tester, String route) async {
    unawaited(Get.toNamed<Object?>(route));
    await tester.pumpAndSettle();
  }

  void onboard({bool pro = false}) {
    session
      ..isAuthenticated = true
      ..hasAcceptedCurrentDisclosures = true
      ..isPro = pro;
  }

  Finder title(String text) =>
      find.descendant(of: find.byType(AppBar), matching: find.text(text));

  group('Home as the first route (a deep link)', () {
    testWidgets('signed out lands on Welcome', (tester) async {
      await boot(tester);

      expect(find.text('Get started'), findsOneWidget);
      expect(title('Home'), findsNothing);
      expect(Get.currentRoute, Routes.welcome);
      expect(Get.key.currentState!.canPop(), isFalse);
    });

    testWidgets('signed in without disclosures lands on Age and risk', (
      tester,
    ) async {
      session.isAuthenticated = true;

      await boot(tester);

      expect(title('Age and risk'), findsOneWidget);
      expect(title('Home'), findsNothing);
      expect(Get.currentRoute, Routes.ageRisk);
      expect(Get.key.currentState!.canPop(), isFalse);
    });

    testWidgets('fully onboarded lands on Home', (tester) async {
      onboard();

      await boot(tester);

      expect(title('Home'), findsOneWidget);
      expect(find.byType(HomeView), findsOneWidget);
      expect(Get.currentRoute, Routes.home);
    });

    testWidgets('the guards read the session again on the next navigation', (
      tester,
    ) async {
      await boot(tester);
      expect(Get.currentRoute, Routes.welcome);

      onboard();
      unawaited(Get.offAllNamed<Object?>(Routes.home));
      await tester.pumpAndSettle();

      expect(title('Home'), findsOneWidget);
      expect(Get.currentRoute, Routes.home);
    });
  });

  group('the AI brief', () {
    final brief = _concrete(Routes.aiBrief);

    testWidgets('a non-Pro user lands on the Pro paywall', (tester) async {
      onboard();
      await boot(tester);

      await open(tester, brief);

      expect(title('Foresight Pro'), findsOneWidget);
      expect(title('AI brief'), findsNothing);
      expect(Get.currentRoute, Routes.pro);
      // The paywall sits on top of Home, so Back returns there.
      expect(Get.previousRoute, Routes.home);
    });

    testWidgets('a Pro user sees it, with the ticker from the path', (
      tester,
    ) async {
      onboard(pro: true);
      await boot(tester);

      await open(tester, brief);

      expect(title('AI brief'), findsOneWidget);
      expect(Get.currentRoute, brief);
      expect(Get.parameters['ticker'], _ticker);
    });

    testWidgets('a signed-out Pro deep link lands on Welcome', (tester) async {
      session.isPro = true;

      await boot(tester, initialRoute: brief);

      expect(find.text('Get started'), findsOneWidget);
      expect(Get.currentRoute, Routes.welcome);
    });
  });

  group('market routes that share a prefix', () {
    testWidgets('resolve to their own screens', (tester) async {
      onboard(pro: true);
      await boot(tester);

      for (final (route, heading) in [
        (Routes.markets, 'Markets'),
        (Routes.marketDetail, 'Market'),
        (Routes.tradeSheet, 'Trade'),
        (Routes.aiBrief, 'AI brief'),
      ]) {
        await open(tester, _concrete(route));

        expect(title(heading), findsOneWidget, reason: route);
        expect(Get.currentRoute, _concrete(route));
      }
    });
  });

  group('an unknown route', () {
    testWidgets('shows the not-found screen, whose button goes home', (
      tester,
    ) async {
      onboard();
      await boot(tester);

      await open(tester, '/does-not-exist');

      expect(find.text('Page not found'), findsOneWidget);
      expect(find.text("We couldn't find that page."), findsOneWidget);
      expect(Get.currentRoute, Routes.notFound);

      await tester.tap(find.text('Go to home'));
      await tester.pumpAndSettle();

      expect(find.text('Page not found'), findsNothing);
      expect(title('Home'), findsOneWidget);
      expect(Get.currentRoute, Routes.home);
      // Home replaced the stack: Back cannot return to the dead end.
      expect(Get.key.currentState!.canPop(), isFalse);
    });

    testWidgets('from deeper in the stack goes back to the same Home', (
      tester,
    ) async {
      onboard();
      await boot(tester);
      final home = Get.find<HomeViewModel>();
      await open(tester, Routes.marketDetailOf('SAMPLE-BTC-27JAN-100K'));
      await open(tester, '/does-not-exist');

      await tester.tap(find.text('Go to home'));
      await tester.pumpAndSettle();

      expect(Get.currentRoute, Routes.home);
      expect(Get.key.currentState!.canPop(), isFalse);
      // The same view model, still open: Home was not opened a second time.
      expect(Get.find<HomeViewModel>(), same(home));
      expect(home.isClosed, isFalse);
      expect(Get.isRegistered<MarketDetailViewModel>(), isFalse);
    });

    testWidgets('as the initial route shows the not-found screen too', (
      tester,
    ) async {
      onboard();

      await boot(tester, initialRoute: '/typo');

      expect(find.text('Page not found'), findsOneWidget);

      await tester.tap(find.text('Go to home'));
      await tester.pumpAndSettle();

      expect(title('Home'), findsOneWidget);
    });

    testWidgets('sends a signed-out user "home" to Welcome', (tester) async {
      await boot(tester, initialRoute: '/typo');

      await tester.tap(find.text('Go to home'));
      await tester.pumpAndSettle();

      expect(find.text('Get started'), findsOneWidget);
      expect(Get.currentRoute, Routes.welcome);
    });

    testWidgets('Routes.notFound itself opens the same screen', (tester) async {
      await boot(tester, initialRoute: Routes.notFound);

      expect(find.text('Page not found'), findsOneWidget);
      expect(Get.currentRoute, Routes.notFound);
    });
  });

  group('a Phase 2 route', () {
    testWidgets('shows not-found while the flag is off, never a crash, for '
        'an eligible user too', (tester) async {
      onboard();
      session.isRealMoneyEligible = true;
      await boot(tester);

      await open(tester, Routes.realMoneyDeposit);

      expect(tester.takeException(), isNull);
      expect(find.text('Page not found'), findsOneWidget);
      expect(title('Add funds'), findsNothing);
      expect(Get.currentRoute, Routes.notFound);
    });

    testWidgets('sends an ineligible user to Home with the flag on', (
      tester,
    ) async {
      onboard();
      featureFlags.remote = const FeatureFlags(realMoneyTrading: true);
      await boot(tester, initialRoute: Routes.realMoneyDeposit);

      expect(title('Add funds'), findsNothing);
      expect(title('Home'), findsOneWidget);
      expect(Get.currentRoute, Routes.home);
    });

    testWidgets('opens for an eligible user with the flag on', (tester) async {
      onboard();
      session.isRealMoneyEligible = true;
      featureFlags.remote = const FeatureFlags(realMoneyTrading: true);
      await boot(tester);

      await open(tester, Routes.realMoneyDeposit);

      expect(title('Add funds'), findsOneWidget);
      expect(Get.currentRoute, Routes.realMoneyDeposit);
    });
  });

  testWidgets('with the flag on, GetX lands the Phase 2 routes where the '
      'redirect walk says, for all 16 session states', (tester) async {
    featureFlags.remote = const FeatureFlags(realMoneyTrading: true);
    await boot(tester);

    for (final state in allSessionStates()) {
      useSession(session, state);
      for (final route in phase2Routes) {
        final landing = expectedLanding(route, state, realMoneyOn: true);
        if (Get.currentRoute == _concrete(landing) &&
            landing != Routes.notFound) {
          unawaited(Get.offAllNamed<Object?>(Routes.notFound));
          await tester.pumpAndSettle();
        }
        unawaited(Get.offAllNamed<Object?>(_concrete(route)));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(
          Get.currentRoute,
          _concrete(landing),
          reason: '$route with ${describeSession(state)}',
        );
      }
    }
  });

  testWidgets('GetX lands every route where the redirect walk says, for all '
      '16 session states', (tester) async {
    await boot(tester);

    for (final state in allSessionStates()) {
      useSession(session, state);
      for (final route in expectedGuards.keys) {
        // Launch has no guard; its view model moves on by design (tested in
        // the launch tests).
        if (route == Routes.launch) continue;
        // Opened without a fill, the order result moves on to the portfolio,
        // which has the same guards (tested in the order result tests).
        final landing = switch (expectedLanding(route, state)) {
          Routes.orderResult => Routes.portfolio,
          final other => other,
        };
        // GetX closes the view model of a page that replaces a page of the
        // same route, so that page never loads. The app never opens a page
        // over itself (it goes back to it with NavigationService.backTo), so
        // this walk steps aside to the not-found page first.
        if (Get.currentRoute == _concrete(landing) &&
            landing != Routes.notFound) {
          unawaited(Get.offAllNamed<Object?>(Routes.notFound));
          await tester.pumpAndSettle();
        }
        unawaited(Get.offAllNamed<Object?>(_concrete(route)));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(
          Get.currentRoute,
          _concrete(landing),
          reason: '$route with ${describeSession(state)}',
        );
      }
    }
  });
}

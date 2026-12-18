import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/app.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/app/theme/app_theme.dart';
import 'package:foresight/app/theme/semantic_colors.dart';
import 'package:foresight/app/translations/app_translations.dart';
import 'package:foresight/app/translations/en_us.dart';
import 'package:foresight/core/network/api_endpoints.dart';
import 'package:foresight/core/network/connection_monitor.dart';
import 'package:foresight/core/security/privacy_cover.dart';
import 'package:foresight/core/security/rasp_service.dart';
import 'package:foresight/core/services/theme_service.dart';
import 'package:foresight/modules/app_lock/app_lock_view.dart';
import 'package:foresight/modules/home/home_view.dart';
import 'package:foresight/modules/offline/offline_banner_view_model.dart';
import 'package:get/get.dart';

import '../helpers/fake_app_lock_service.dart';
import '../helpers/fake_rasp_service.dart';
import '../helpers/fake_screen_protection_service.dart';
import '../helpers/fake_secure_storage_service.dart';
import '../helpers/fake_servers.dart';
import '../helpers/fake_session_manager.dart';
import '../helpers/recording_api_client.dart';
import '../helpers/screen_harness.dart';
import '../helpers/test_initial_binding.dart';

void main() {
  late FakeSessionManager session;

  setUp(() => session = FakeSessionManager());

  tearDown(Get.reset);

  Future<void> boot(
    WidgetTester tester, {
    FakeAppLockService? appLock,
    FakeScreenProtectionService? screenProtection,
  }) async {
    await tester.pumpWidget(
      ForesightApp(
        initialBinding: TestInitialBinding(
          session: session,
          api: RecordingApiClient(onboardedServer),
          appLock: appLock,
          screenProtection: screenProtection,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  void onboard() => session
    ..isAuthenticated = true
    ..hasAcceptedCurrentDisclosures = true;

  Finder appBarTitle(String text) =>
      find.descendant(of: find.byType(AppBar), matching: find.text(text));

  BuildContext screenContext(WidgetTester tester) =>
      tester.element(find.byType(Scaffold));

  for (final signedIn in [false, true]) {
    testWidgets('an outdated build blocks launch, signed in $signedIn', (
      tester,
    ) async {
      session.isAuthenticated = signedIn;
      final api = RecordingApiClient(
        (call) => <String, Object?>{
          'featureFlags': <String, Object?>{},
          'minAppVersion': '999.0.0',
          'disclosures': <String, Object?>{
            'version': 'v1',
            'howContractsWork': 'How',
            'riskDisclosure': 'Risk',
          },
        },
      );
      await tester.pumpWidget(
        ForesightApp(
          initialBinding: TestInitialBinding(session: session, api: api),
        ),
      );
      await tester.pump();
      await expectAccessibleScreen(tester);
      expect(api.calls.single.path, ApiEndpoints.config);
      expect(api.calls.single.authenticated, isFalse);
      expect(Get.currentRoute, Routes.launch);
      expect(find.text('Please update Foresight to continue.'), findsOneWidget);
      expect(find.text('Get started'), findsNothing);
    });
  }

  testWidgets('a device warning allows practice and appears only once', (
    tester,
  ) async {
    final rasp = FakeRaspService()..emit(SecuritySignal.hooks);
    await tester.pumpWidget(
      ForesightApp(
        initialBinding: TestInitialBinding(
          session: session,
          api: RecordingApiClient(onboardedServer),
          rasp: rasp,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await expectAccessibleScreen(tester);
    expect(find.textContaining('security risk'), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    rasp.emit(SecuritySignal.debugger);
    await tester.pump();
    expect(find.textContaining('security risk'), findsNothing);
    expect(find.text('Get started'), findsOneWidget);
    await rasp.close();
  });

  testWidgets('signed out, it boots through Launch to Welcome', (tester) async {
    await boot(tester);

    expect(Get.currentRoute, Routes.welcome);
    expect(find.text('Get started'), findsOneWidget);
    expect(Get.key.currentState!.canPop(), isFalse);
  });

  testWidgets('signed in, Launch loads the server state and shows Home', (
    tester,
  ) async {
    session.isAuthenticated = true;

    await boot(tester);

    expect(session.hasAcceptedCurrentDisclosures, isTrue);
    expect(Get.currentRoute, Routes.home);
    expect(Get.key.currentState!.canPop(), isFalse);
    expect(appBarTitle('Home'), findsOneWidget);
    expect(find.byType(HomeView), findsOneWidget);
  });

  testWidgets('an unknown route shows the not-found screen', (tester) async {
    await boot(tester);

    unawaited(Get.toNamed<Object?>('/no-such-route'));
    await tester.pumpAndSettle();

    expect(find.text('Page not found'), findsOneWidget);
    expect(find.text('Go to home'), findsOneWidget);
  });

  testWidgets('it uses the light theme, which carries SemanticColors', (
    tester,
  ) async {
    await boot(tester);

    final theme = Theme.of(screenContext(tester));
    expect(theme.brightness, Brightness.light);
    expect(theme.colorScheme, AppTheme.light.colorScheme);
    expect(theme.extension<SemanticColors>(), SemanticColors.light);
    expect(
      SemanticColors.of(screenContext(tester)),
      same(theme.extension<SemanticColors>()),
    );
  });

  testWidgets('it follows the phone into dark mode and back', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await boot(tester);

    var theme = Theme.of(screenContext(tester));
    expect(theme.brightness, Brightness.dark);
    expect(theme.colorScheme, AppTheme.dark.colorScheme);
    expect(SemanticColors.of(screenContext(tester)), SemanticColors.dark);

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();
    theme = Theme.of(screenContext(tester));
    expect(theme.brightness, Brightness.light);
    expect(theme.colorScheme, AppTheme.light.colorScheme);
  });

  testWidgets('the theme picked in Profile wins over the phone', (
    tester,
  ) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final theme = StoredThemeService(storage: FakeSecureStorageService());
    await theme.set(ThemeChoice.light);
    await tester.pumpWidget(
      ForesightApp(
        initialBinding: TestInitialBinding(
          session: session,
          api: RecordingApiClient(onboardedServer),
        ),
        theme: theme,
      ),
    );
    await tester.pumpAndSettle();
    expect(Theme.of(screenContext(tester)).brightness, Brightness.light);

    await theme.set(ThemeChoice.dark);
    await tester.pumpAndSettle();
    expect(Theme.of(screenContext(tester)).brightness, Brightness.dark);
    expect(SemanticColors.of(screenContext(tester)), SemanticColors.dark);

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    await theme.set(ThemeChoice.system);
    await tester.pumpAndSettle();
    expect(Theme.of(screenContext(tester)).brightness, Brightness.light);
  });

  test('each choice maps to its theme mode', () {
    expect(ThemeChoice.values.map(ForesightApp.modeFor), <ThemeMode>[
      ThemeMode.system,
      ThemeMode.light,
      ThemeMode.dark,
    ]);
  });

  testWidgets('it shows translated text, never raw keys', (tester) async {
    await boot(tester);

    expect(Get.locale, AppTranslations.locale);
    expect(tester.widget<Title>(find.byType(Title)).title, enUs['app.name']);
    for (final key in enUs.keys) {
      expect(find.text(key), findsNothing, reason: 'raw key "$key" shown');
    }
    final texts = tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => t.data)
        .whereType<String>();
    expect(texts, isNotEmpty);
    for (final text in texts) {
      expect(text, isNot(contains('@')), reason: 'unfilled parameter');
      expect(
        text,
        isNot(matches(RegExp(r'^[a-z0-9_]+(\.[a-z0-9_]+)+$'))),
        reason: '"$text" looks like a translation key',
      );
    }
  });

  testWidgets('the privacy cover and the app lock sit above the navigator', (
    tester,
  ) async {
    await boot(tester);

    final navigator = find.byType(Navigator).first;
    expect(
      find.ancestor(of: navigator, matching: find.byType(AppLockView)),
      findsOneWidget,
    );
    expect(
      find.ancestor(
        of: find.byType(AppLockView),
        matching: find.byType(PrivacyCover),
      ),
      findsOneWidget,
    );
  });

  testWidgets('when locked, the lock screen covers every route until the '
      'user unlocks', (tester) async {
    onboard();
    final lock = FakeAppLockService(locked: true);

    await boot(tester, appLock: lock);
    unawaited(Get.toNamed<Object?>(Routes.portfolio));
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.portfolio);
    expect(find.text('Foresight is locked'), findsOneWidget);
    expect(
      tester.widget<IgnorePointer>(
        find
            .ancestor(
              of: find.byType(Navigator).first,
              matching: find.byType(IgnorePointer),
            )
            .first,
      ),
      isA<IgnorePointer>().having((w) => w.ignoring, 'ignoring', isTrue),
    );

    await tester.tap(find.text('Unlock'));
    await tester.pumpAndSettle();

    expect(lock.unlockCalls, 1);
    expect(find.text('Foresight is locked'), findsNothing);
    expect(appBarTitle('Portfolio'), findsOneWidget);
  });

  testWidgets('only the trade sheet, profile and account deletion block '
      'screenshots, and only while open', (tester) async {
    onboard();
    final screen = FakeScreenProtectionService();
    await boot(tester, screenProtection: screen);

    for (final route in <String>[
      Routes.tradeSheet,
      Routes.profile,
      Routes.accountDeletion,
    ]) {
      unawaited(Get.toNamed<Object?>(route));
      await tester.pumpAndSettle();
      expect(screen.isProtected, isTrue, reason: route);

      Get.back<Object?>();
      await tester.pumpAndSettle();
      expect(screen.isProtected, isFalse, reason: route);
    }

    unawaited(Get.toNamed<Object?>(Routes.markets));
    await tester.pumpAndSettle();
    expect(screen.acquireCalls, 3);
    expect(screen.isProtected, isFalse);
  });

  group('offline banner (Sprint 18)', () {
    const banner = "You're offline. Some information may be out of date.";

    Future<ConnectionMonitor> bootWith(
      WidgetTester tester, {
      FakeAppLockService? appLock,
    }) async {
      onboard();
      final connection = ConnectionMonitor();
      addTearDown(connection.close);
      await tester.pumpWidget(
        ForesightApp(
          initialBinding: TestInitialBinding(
            session: session,
            api: RecordingApiClient(onboardedServer),
            connection: connection,
            appLock: appLock,
          ),
        ),
      );
      await tester.pumpAndSettle();
      return connection;
    }

    testWidgets('shows over Home while the backend cannot be reached', (
      tester,
    ) async {
      final connection = await bootWith(tester);
      expect(find.byType(HomeView), findsOneWidget);
      expect(find.text(banner), findsNothing);

      connection.reportUnreachable();
      await tester.pump();
      expect(find.text(banner), findsOneWidget);
      expect(find.byType(HomeView), findsOneWidget);

      connection.reportReachable();
      await tester.pump();
      expect(find.text(banner), findsNothing);
    });

    testWidgets('the app lock hides it from touch and screen readers', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final connection = await bootWith(
        tester,
        appLock: FakeAppLockService(locked: true),
      );
      connection.reportUnreachable();
      await tester.pump();

      expect(find.bySemanticsLabel(banner), findsNothing);
      await tester.tap(find.text('Try again').first, warnIfMissed: false);
      await tester.pump();
      expect(Get.find<OfflineBannerViewModel>().checking.value, isFalse);
      handle.dispose();
      connection.reportReachable();
    });
  });
}

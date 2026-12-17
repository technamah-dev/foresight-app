// The Phase 2 shells over the dev mock API (assets/mocks). The mock keeps
// real money off (its config turns the flag off and its region check says
// no), so nothing shows and the routes are not found. With a build that
// allows real money, the flag on and a region check that says yes, the entry
// points open the hub, each step, the real-money limits and an order, and
// every action ends at the Kalshi TSV stub.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/core/config/feature_flags.dart';
import 'package:foresight/core/config/flavor.dart';
import 'package:foresight/core/security/biometric_service.dart';
import 'package:foresight/data/datasources/mock/mock_routes.dart';
import 'package:foresight/data/realtime/realtime_service.dart';
import 'package:get/get.dart';

import '../helpers/fake_biometric_service.dart';
import '../helpers/fake_dialog_service.dart';
import '../helpers/fake_realtime_service.dart';
import '../helpers/fake_session_manager.dart';
import '../helpers/flow_harness.dart';
import '../helpers/mock_api_client.dart';
import '../helpers/test_initial_binding.dart';

/// [body], a JSON object, with [changes] on top.
Map<String, Object?> _with(Object? body, Map<String, Object?> changes) =>
    <String, Object?>{...body! as Map<String, Object?>, ...changes};

/// The dev mock with real money on: the flag on in `/config`, and a region
/// check that allows real money.
final List<MockRoute> _realMoneyOn = <MockRoute>[
  MockRoute(
    method: 'GET',
    pattern: RegExp(r'^/config$'),
    fixture: 'config/config.json',
    transform: (body, _) => _with(body, <String, Object?>{
      'featureFlags': _with(
        (body! as Map<String, Object?>)['featureFlags'],
        <String, Object?>{'realMoneyTrading': true},
      ),
    }),
  ),
  MockRoute(
    method: 'POST',
    pattern: RegExp(r'^/eligibility/check$'),
    fixture: 'eligibility/check.json',
    transform: (body, _) => _with(body, <String, Object?>{
      'realMoneyAllowed': true,
      'region': 'US',
      'reasons': <String>[],
    }),
  ),
  ...MockRoutes.all,
];

const _notAvailable = 'real_money.not_available';

void main() {
  late FakeSessionManager session;
  late FakeDialogService dialog;
  late FakeBiometricService biometrics;

  setUp(() {
    session = FakeSessionManager()
      ..isAuthenticated = true
      ..hasAcceptedCurrentDisclosures = true;
    dialog = FakeDialogService();
    biometrics = FakeBiometricService();
  });

  tearDown(() async {
    Get.reset();
    await session.close();
  });

  Future<void> boot(WidgetTester tester, {bool realMoney = false}) =>
      bootToHome(
        tester,
        TestInitialBinding(
          session: session,
          api: mockApiClient(routes: realMoney ? _realMoneyOn : null),
          featureFlags: FeatureFlagService(
            flavor: Flavor.dev,
            realMoneyAllowedByBuild: realMoney,
          ),
          biometrics: biometrics,
          dialog: dialog,
          realtime: FakeRealtimeService(status: RealtimeStatus.live),
        ),
        realMoneyAllowed: realMoney,
      );

  Finder title(String text) =>
      find.descendant(of: find.byType(AppBar), matching: find.text(text));

  Future<void> openTab(WidgetTester tester, String label) =>
      tapAndSettle(tester, find.text(label).last);

  Future<void> reveal(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(
      finder,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
  }

  Future<void> back(WidgetTester tester) async {
    await tester.pageBack();
    await tester.pumpAndSettle();
  }

  testWidgets('with real money off, as in the dev mock, no entry point shows '
      'and the hub is not found', (tester) async {
    await boot(tester);

    await tapAndSettle(tester, find.text(bitcoinTitle));
    expect(find.text('Buy Yes'), findsOneWidget);
    expect(find.text('Trade with real money'), findsNothing);
    await back(tester);

    await openTab(tester, 'Profile');
    await reveal(tester, find.text('Session reminders'));
    expect(find.text('Real-money account'), findsNothing);

    unawaited(Get.toNamed<Object?>(Routes.realMoney));
    await tester.pumpAndSettle();
    expect(Get.currentRoute, Routes.notFound);
    expect(session.isRealMoneyEligible, isFalse);
  });

  testWidgets('with real money on for an eligible user: the hub, each step, '
      'the real-money limits and an order, each ending at the stub', (
    tester,
  ) async {
    await boot(tester, realMoney: true);
    expect(session.isRealMoneyEligible, isTrue);

    // Profile's Real-money account opens the hub.
    await openTab(tester, 'Profile');
    await reveal(tester, find.text('Real-money account'));
    await tapAndSettle(tester, find.text('Real-money account'));
    expect(Get.currentRoute, Routes.realMoney);
    expect(find.textContaining('[TODO: Kalshi TSV details'), findsOneWidget);

    // Each step ends at the stub.
    for (final (step, action) in <(String, String)>[
      ('Verify identity', 'Start verification'),
      ('Add funds', 'Continue'),
      ('Withdraw', 'Continue'),
    ]) {
      await tapAndSettle(tester, find.text(step));
      expect(title(step), findsOneWidget);
      await tapAndSettle(tester, find.text(action));
      await back(tester);
    }
    expect(dialog.messages, <String>[
      _notAvailable,
      _notAvailable,
      _notAvailable,
    ]);

    // The hub's Real-money limits: Limits, with its Phase 2 section.
    await tapAndSettle(tester, find.text('Real-money limits'));
    expect(title('Limits'), findsOneWidget);
    await reveal(tester, find.text('Self-exclusion'));
    expect(find.text('Self-exclusion'), findsOneWidget);
    await back(tester);
    await back(tester);

    // Market detail's Trade with real money opens the order.
    await openTab(tester, 'Home');
    await tapAndSettle(tester, find.text(bitcoinTitle));
    await tapAndSettle(tester, find.text('Trade with real money'));
    expect(Get.currentRoute, Routes.realMoneyOrderOf(bitcoin));
    expect(find.text(bitcoinTitle), findsOneWidget);

    await tapAndSettle(tester, find.text('Place order'));

    expect(biometrics.reasons, <BiometricReason>[
      BiometricReason.sensitiveAction,
    ]);
    expect(dialog.messages.last, _notAvailable);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/core/config/feature_flags.dart';
import 'package:foresight/core/config/flavor.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/security/rasp_service.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/models/eligibility.dart';
import 'package:foresight/data/repositories/eligibility_repository.dart';
import 'package:foresight/domain/real_money_gate.dart';
import 'package:foresight/modules/real_money/eligibility_gate/eligibility_gate_view.dart';
import 'package:foresight/modules/real_money/eligibility_gate/eligibility_gate_view_model.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/fake_navigation_service.dart';
import '../../../helpers/fake_rasp_service.dart';
import '../../../helpers/fake_session_manager.dart';
import '../../../helpers/screen_harness.dart';

class _Eligibility extends Mock implements EligibilityRepository;

void main() {
  late _Eligibility eligibility;
  late FakeNavigationService navigation;
  late FakeRaspService rasp;
  late FeatureFlagService flags;

  setUp(() {
    eligibility = _Eligibility();
    navigation = FakeNavigationService();
    rasp = FakeRaspService();
    flags = FeatureFlagService(
      flavor: Flavor.staging,
      realMoneyAllowedByBuild: true,
    )..remote = const FeatureFlags(realMoneyTrading: true);
  });

  tearDown(() async {
    Get.reset();
    await rasp.close();
  });

  Future<void> open(
    WidgetTester tester, {
    Result<Eligibility> answer = const Ok<Eligibility>(
      Eligibility(practiceAllowed: true, realMoneyAllowed: true),
    ),
    double textScale = 1,
  }) async {
    when(() => eligibility.check()).thenAnswer((_) async => answer);
    final session = FakeSessionManager(
      isAuthenticated: true,
      hasAcceptedCurrentDisclosures: true,
      isRealMoneyEligible: true,
    );
    Get.put<EligibilityGateViewModel>(
      EligibilityGateViewModel(
        eligibility: eligibility,
        session: session,
        gate: RealMoneyGate(flags: flags, session: session, rasp: rasp),
        navigation: navigation,
      ),
    );
    await pumpScreen(tester, const EligibilityGateView(), textScale: textScale);
    await tester.pump();
  }

  ListTile tile(WidgetTester tester, String title) =>
      tester.widget<ListTile>(find.widgetWithText(ListTile, title));

  testWidgets('eligible: the steps, Limits, support and the disclaimer, all '
      'placeholders', (tester) async {
    await open(tester);
    await expectAccessibleScreen(tester);

    expect(find.text('Real money'), findsOneWidget);
    expect(find.textContaining('[TODO: Kalshi TSV details'), findsOneWidget);
    for (final step in <String>['Verify identity', 'Add funds', 'Withdraw']) {
      expect(tile(tester, step).enabled, isTrue, reason: step);
    }
    expect(find.text('Real-money limits'), findsOneWidget);
    expect(find.text('Support'), findsOneWidget);
    expect(find.textContaining('1-800-GAMBLER'), findsOneWidget);
    expect(
      find.textContaining('[TODO: real-money disclosures'),
      findsOneWidget,
    );
    expect(find.textContaining('blocked'), findsNothing);
  });

  testWidgets('each step opens its screen', (tester) async {
    await open(tester);

    for (final step in <String>[
      'Verify identity',
      'Add funds',
      'Withdraw',
      'Real-money limits',
    ]) {
      await tester.tap(find.text(step));
    }

    expect(
      [for (final call in navigation.calls) call.route],
      <String>[
        Routes.realMoneyVerify,
        Routes.realMoneyDeposit,
        Routes.realMoneyWithdraw,
        Routes.limits,
      ],
    );
  });

  testWidgets('a compromised device: the steps say why and stay shut; Limits '
      'still opens', (tester) async {
    rasp.emit(SecuritySignal.privilegedAccess);
    await open(tester);

    expect(
      find.text(
        'For your security, real-money actions are blocked on this device.',
      ),
      findsOneWidget,
    );
    for (final step in <String>['Verify identity', 'Add funds', 'Withdraw']) {
      expect(tile(tester, step).enabled, isFalse, reason: step);
      await tester.tap(find.text(step));
    }
    await tester.tap(find.text('Real-money limits'));

    expect(
      [for (final call in navigation.calls) call.route],
      <String>[Routes.limits],
    );
  });

  testWidgets('not in the region: says so and offers practice, never a VPN', (
    tester,
  ) async {
    await open(
      tester,
      answer: const Ok<Eligibility>(
        Eligibility(practiceAllowed: true, realMoneyAllowed: false),
      ),
    );

    expect(
      find.text("Real money isn't available in your region"),
      findsOneWidget,
    );
    expect(
      find.text('You can keep forecasting with practice points.'),
      findsOneWidget,
    );
    expect(find.text('Verify identity'), findsNothing);
    expect(find.textContaining('VPN'), findsNothing);
  });

  testWidgets('the flag off: not available right now', (tester) async {
    flags.remote = const FeatureFlags();
    await open(tester);

    expect(find.text("Real money isn't available right now"), findsOneWidget);
    expect(find.text('Verify identity'), findsNothing);
  });

  testWidgets('a failed check offers Try again, which reads it again', (
    tester,
  ) async {
    await open(tester, answer: const Err<Eligibility>(NetworkFailure()));
    when(() => eligibility.check()).thenAnswer(
      (_) async => const Ok<Eligibility>(
        Eligibility(practiceAllowed: true, realMoneyAllowed: true),
      ),
    );

    await tester.tap(find.text('Try again'));
    await tester.pump();

    expect(find.text('Verify identity'), findsOneWidget);
    verify(() => eligibility.check()).called(2);
  });

  testWidgets('fits at 200% text', (tester) async {
    await open(tester, textScale: 2);
    await tester.scrollUntilVisible(find.text('Real-money limits'), 200);
    await tester.pumpAndSettle();
    await expectAccessibleScreen(tester);

    expect(tester.takeException(), isNull);
  });
}

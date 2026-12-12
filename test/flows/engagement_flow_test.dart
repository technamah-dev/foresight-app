// An onboarded user over the dev mock API (assets/mocks) reaches the
// Sprint 5 screens through the app's own links: Portfolio's Invite friends,
// the bell on Market detail, and Profile's Alerts and Limits.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/data/realtime/realtime_service.dart';
import 'package:get/get.dart';

import '../helpers/fake_biometric_service.dart';
import '../helpers/fake_dialog_service.dart';
import '../helpers/fake_realtime_service.dart';
import '../helpers/fake_session_manager.dart';
import '../helpers/flow_harness.dart';
import '../helpers/mock_api_client.dart';
import '../helpers/recording_analytics_service.dart';
import '../helpers/test_initial_binding.dart';

void main() {
  late FakeSessionManager session;

  setUp(() {
    session = FakeSessionManager()
      ..isAuthenticated = true
      ..hasAcceptedCurrentDisclosures = true;
  });

  tearDown(() async {
    Get.reset();
    await session.close();
  });

  Future<void> boot(WidgetTester tester) => bootToHome(
    tester,
    TestInitialBinding(
      session: session,
      api: mockApiClient(),
      biometrics: FakeBiometricService(),
      dialog: FakeDialogService(),
      analytics: RecordingAnalyticsService(),
      realtime: FakeRealtimeService(status: RealtimeStatus.live),
    ),
  );

  Finder title(String text) =>
      find.descendant(of: find.byType(AppBar), matching: find.text(text));

  testWidgets('Portfolio links to Invite friends', (tester) async {
    await boot(tester);

    await tapAndSettle(tester, find.text('Portfolio').last);
    await tapAndSettle(tester, find.text('Invite friends'));

    expect(title('Invite friends'), findsOneWidget);
    expect(find.text('Copy'), findsOneWidget);
  });

  testWidgets("the bell on Market detail opens the market's alerts", (
    tester,
  ) async {
    await boot(tester);
    unawaited(Get.toNamed<Object?>(Routes.marketDetailOf(bitcoin)));
    await tester.pumpAndSettle();

    await tapAndSettle(tester, find.byTooltip('Alerts for this market'));

    expect(title('Market alerts'), findsOneWidget);
    expect(find.text(bitcoinTitle), findsOneWidget);
    expect(find.text('Big price moves'), findsOneWidget);
    expect(find.text('Closing soon'), findsOneWidget);
  });

  testWidgets('the Profile tab opens Alerts', (tester) async {
    await boot(tester);

    await tapAndSettle(tester, find.text('Profile').last);
    expect(title('Profile and settings'), findsOneWidget);
    await tapAndSettle(tester, find.text('Alerts'));

    expect(title('Alerts'), findsOneWidget);
  });

  testWidgets('the Profile tab opens Limits, with the reminder off', (
    tester,
  ) async {
    await boot(tester);

    await tapAndSettle(tester, find.text('Profile').last);
    await tapAndSettle(tester, find.text('profile.reminders'.tr));

    expect(title('Limits'), findsOneWidget);
    expect(find.text('Off'), findsOneWidget);
  });
}

// An onboarded user over the dev mock API (assets/mocks) reaches the
// Sprint 5 screens through the app's own links: Portfolio's Invite friends,
// Profile's Alerts and Limits, and on Market detail the bell (a market alert
// asks once for notifications) and the AI brief card, which opens the
// paywall until the dev mock store sells Pro.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/core/services/dialog_service.dart';
import 'package:foresight/core/services/purchases_service.dart';
import 'package:foresight/core/services/push_service.dart';
import 'package:foresight/data/datasources/mock/mock_account_state.dart';
import 'package:foresight/data/datasources/mock/mock_purchases_service.dart';
import 'package:foresight/data/datasources/mock/mock_routes.dart';
import 'package:foresight/data/realtime/realtime_service.dart';
import 'package:get/get.dart';

import '../helpers/fake_biometric_service.dart';
import '../helpers/fake_dialog_service.dart';
import '../helpers/fake_push_service.dart';
import '../helpers/fake_realtime_service.dart';
import '../helpers/fake_session_manager.dart';
import '../helpers/flow_harness.dart';
import '../helpers/mock_api_client.dart';
import '../helpers/recording_analytics_service.dart';
import '../helpers/test_initial_binding.dart';

void main() {
  late FakeSessionManager session;
  late RecordingAnalyticsService analytics;

  setUp(() {
    session = FakeSessionManager()
      ..isAuthenticated = true
      ..hasAcceptedCurrentDisclosures = true;
    analytics = RecordingAnalyticsService();
  });

  tearDown(() async {
    Get.reset();
    await session.close();
  });

  /// Boots to Home. [account] backs the mock `/me`: it says whether the user
  /// has Pro, and the dev mock store's purchase turns Pro on in it.
  Future<void> boot(
    WidgetTester tester, {
    MockAccountState? account,
    PushService? push,
    PurchasesService? purchases,
    DialogService? dialog,
  }) => bootToHome(
    tester,
    TestInitialBinding(
      session: session,
      api: mockApiClient(routes: MockRoutes.build(account: account)),
      biometrics: FakeBiometricService(),
      dialog: dialog ?? FakeDialogService(),
      analytics: analytics,
      realtime: FakeRealtimeService(status: RealtimeStatus.live),
      push: push,
      purchases: purchases,
    ),
  );

  Finder title(String text) =>
      find.descendant(of: find.byType(AppBar), matching: find.text(text));

  /// Market detail, from Home's featured market.
  Future<void> openBitcoin(WidgetTester tester) =>
      tapAndSettle(tester, find.text(bitcoinTitle));

  /// Whether the market alert labelled [label] is on.
  bool alertOn(WidgetTester tester, String label) => tester
      .widget<SwitchListTile>(find.widgetWithText(SwitchListTile, label))
      .value;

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
    await openBitcoin(tester);

    await tapAndSettle(tester, find.byTooltip('Alerts for this market'));

    expect(title('Market alerts'), findsOneWidget);
    expect(find.text(bitcoinTitle), findsOneWidget);
    expect(find.text('Big price moves'), findsOneWidget);
    expect(find.text('Closing soon'), findsOneWidget);
  });

  testWidgets('a market alert turned on asks once for notifications', (
    tester,
  ) async {
    final push = FakePushService();
    addTearDown(push.close);
    await boot(tester, push: push);
    await openBitcoin(tester);
    await tapAndSettle(tester, find.byTooltip('Alerts for this market'));

    // The mock lists a big price moves alert for this market.
    expect(alertOn(tester, 'Big price moves'), isTrue);
    expect(alertOn(tester, 'Result'), isFalse);
    await tapAndSettle(tester, find.widgetWithText(SwitchListTile, 'Result'));

    expect(alertOn(tester, 'Result'), isTrue);
    expect(push.requests, 1);
    expect(analytics.names, contains('alert_created'));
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

  testWidgets('a Pro user reads the AI brief from Market detail', (
    tester,
  ) async {
    await boot(tester, account: MockAccountState()..isPro = true);
    await openBitcoin(tester);

    await tapAndSettle(tester, find.text('Read the brief'));

    expect(title('AI brief'), findsOneWidget);
    expect(find.text('Why the odds moved'), findsOneWidget);
  });

  testWidgets('Pro from the dev mock store unlocks the AI brief', (
    tester,
  ) async {
    final account = MockAccountState();
    await boot(
      tester,
      account: account,
      purchases: MockPurchasesService(account),
      dialog: const GetDialogService(),
    );
    await openBitcoin(tester);

    await tapAndSettle(tester, find.text('Unlock with Pro'));
    expect(title('Foresight Pro'), findsOneWidget);
    expect(find.text('[TODO: price]'), findsNWidgets(2));
    await tapAndSettle(tester, find.text('Subscribe'));

    // Back on Market detail, whose brief card now opens the brief.
    expect(account.isPro, isTrue);
    expect(Get.currentRoute, Routes.marketDetailOf(bitcoin));
    expect(find.text('You have Pro.'), findsOneWidget);
    await tester.pump(GetDialogService.messageDuration);
    await tester.pumpAndSettle();
    await tapAndSettle(tester, find.text('Read the brief'));

    expect(title('AI brief'), findsOneWidget);
    expect(
      analytics.names,
      containsAllInOrder(<String>['paywall_viewed', 'pro_purchased']),
    );
  });
}

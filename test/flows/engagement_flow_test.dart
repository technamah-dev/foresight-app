// An onboarded user over the dev mock API (assets/mocks) walks the Sprint 5
// screens through the app's own links, as section 7 of
// docs/sprints/SPRINT5_SPEC.md lists them:
// - Profile → Get Pro → subscribe (the dev mock store) → Market detail →
//   AI brief, and the brief card's own way to the paywall and back;
// - Market detail → bell → a result alert → Alerts → delete;
// - Invite friends → copy → leaderboard;
// - Limits → every 30 minutes → the reminder after 30 minutes.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/app/startup/session_reminder_service.dart';
import 'package:foresight/core/services/dialog_service.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/core/services/purchases_service.dart';
import 'package:foresight/core/services/push_service.dart';
import 'package:foresight/data/datasources/mock/mock_account_state.dart';
import 'package:foresight/data/datasources/mock/mock_purchases_service.dart';
import 'package:foresight/data/datasources/mock/mock_routes.dart';
import 'package:foresight/data/datasources/remote/limits_remote_data_source.dart';
import 'package:foresight/data/realtime/realtime_service.dart';
import 'package:foresight/data/repositories/impl/engagement_repositories.dart';
import 'package:foresight/modules/library/library_page.dart';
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
  late FakeDialogService dialog;
  late RecordingAnalyticsService analytics;

  setUp(() {
    session = FakeSessionManager()
      ..isAuthenticated = true
      ..hasAcceptedCurrentDisclosures = true;
    dialog = FakeDialogService();
    analytics = RecordingAnalyticsService();
  });

  tearDown(() async {
    Get.reset();
    await session.close();
  });

  /// Boots to Home. [account] backs the mock `/me`: it says whether the user
  /// has Pro, and the dev mock store's purchase turns Pro on in it. Messages
  /// and confirmations go to [dialog] unless [messages] shows them for real.
  Future<void> boot(
    WidgetTester tester, {
    MockAccountState? account,
    PushService? push,
    PurchasesService? purchases,
    SessionReminderService? reminders,
    DialogService? messages,
  }) => bootToHome(
    tester,
    TestInitialBinding(
      session: session,
      api: mockApiClient(routes: MockRoutes.build(account: account)),
      biometrics: FakeBiometricService(),
      dialog: messages ?? dialog,
      analytics: analytics,
      realtime: FakeRealtimeService(status: RealtimeStatus.live),
      push: push,
      purchases: purchases,
      reminders: reminders,
    ),
  );

  Finder title(String text) =>
      find.descendant(of: find.byType(AppBar), matching: find.text(text));

  Future<void> openTab(WidgetTester tester, String label) =>
      tapAndSettle(tester, find.text(label).last);

  /// Market detail, from Home's featured market.
  Future<void> openBitcoin(WidgetTester tester) =>
      tapAndSettle(tester, find.text(bitcoinTitle));

  Future<void> back(WidgetTester tester) async {
    await tester.pageBack();
    await tester.pumpAndSettle();
  }

  Future<void> reveal(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(
      finder,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
  }

  /// Whether the market alert labelled [label] is on.
  bool alertOn(WidgetTester tester, String label) => tester
      .widget<SwitchListTile>(find.widgetWithText(SwitchListTile, label))
      .value;

  testWidgets('Profile reviews and ends only other sessions', (tester) async {
    await boot(tester);
    await openTab(tester, 'Profile');
    final review = find.text('Other sessions');
    await reveal(tester, review);
    dialog.confirmAnswer = false;
    await tapAndSettle(tester, review);
    expect(dialog.confirms.last.messageKey, 'profile.sessions_many');
    dialog.confirmAnswer = true;
    await tapAndSettle(tester, review);
    expect(dialog.messages.last, 'profile.sessions_ended');
    await tapAndSettle(tester, review);
    expect(dialog.messages.last, 'profile.sessions_none');
    expect(session.signOuts, isEmpty);
    expect(title('Profile and settings'), findsOneWidget);
  });

  testWidgets('Profile → Get Pro → subscribe → Market detail → AI brief', (
    tester,
  ) async {
    final account = MockAccountState();
    await boot(
      tester,
      account: account,
      purchases: MockPurchasesService(account),
    );

    await openTab(tester, 'Profile');
    await tapAndSettle(tester, find.text('Get Pro'));
    expect(title('Foresight Pro'), findsOneWidget);
    expect(find.text('[TODO: price]'), findsNWidgets(2));
    await tapAndSettle(tester, find.text('Subscribe'));

    // Back on Profile, which reads the account again.
    expect(account.isPro, isTrue);
    expect(dialog.messages, contains('pro.welcome'));
    expect(title('Profile and settings'), findsOneWidget);
    expect(find.text('Pro is on'), findsOneWidget);

    await openTab(tester, 'Home');
    await openBitcoin(tester);
    await tapAndSettle(tester, find.text('Read the brief'));
    expect(title('AI brief'), findsOneWidget);
    expect(find.text('Why the odds moved'), findsOneWidget);
    expect(
      analytics.names,
      containsAllInOrder(<String>[
        'paywall_viewed',
        'pro_purchased',
        'ai_brief_viewed',
      ]),
    );
  });

  testWidgets('the brief card\'s paywall says "You have Pro." and goes back', (
    tester,
  ) async {
    final account = MockAccountState();
    await boot(
      tester,
      account: account,
      purchases: MockPurchasesService(account),
      messages: const GetDialogService(),
    );
    await openBitcoin(tester);

    await tapAndSettle(tester, find.text('Unlock with Pro'));
    expect(title('Foresight Pro'), findsOneWidget);
    await tapAndSettle(tester, find.text('Subscribe'));

    // The message shows over Market detail, whose card now opens the brief.
    expect(Get.currentRoute, Routes.marketDetailOf(bitcoin));
    expect(find.text('You have Pro.'), findsOneWidget);
    await tester.pump(GetDialogService.messageDuration);
    await tester.pumpAndSettle();
    await tapAndSettle(tester, find.text('Read the brief'));

    expect(title('AI brief'), findsOneWidget);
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

  testWidgets('save from detail, revisit and remove from the watchlist', (
    tester,
  ) async {
    await boot(tester);
    await openBitcoin(tester);
    await tapAndSettle(tester, find.byTooltip('Save to watchlist'));
    expect(find.byTooltip('Remove from watchlist'), findsOneWidget);
    await back(tester);
    await tapAndSettle(tester, find.byTooltip('Watchlist'));
    expect(title('Watchlist'), findsOneWidget);
    final field = find.byType(TextField);
    await tester.enterText(field, 'unmatched');
    await tester.pumpAndSettle();
    expect(find.text(bitcoinTitle), findsNothing);
    await tapAndSettle(tester, find.text('Show all saved markets'));
    await tester.enterText(field, 'bItCoIn');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    await tapAndSettle(tester, find.byTooltip('Sort watchlist'));
    await tapAndSettle(
      tester,
      find.byType(CheckedPopupMenuItem<WatchlistOrder>).at(1),
    );
    await tester.drag(find.text(bitcoinTitle), const Offset(0, 350));
    await tester.pumpAndSettle();
    expect(find.text('Oldest saved'), findsOneWidget);
    expect(find.text('bItCoIn'), findsOneWidget);
    await tapAndSettle(tester, find.text(bitcoinTitle));
    expect(find.byTooltip('Remove from watchlist'), findsOneWidget);
    await back(tester);
    expect(find.text('Oldest saved'), findsOneWidget);
    expect(find.text('bItCoIn'), findsOneWidget);
    await tapAndSettle(tester, find.byTooltip('Clear search'));
    await tapAndSettle(tester, find.byTooltip('Remove from watchlist'));
    expect(find.textContaining('Tap the bookmark'), findsOneWidget);
  });

  testWidgets(
    'push pause keeps inbox available and bulk reads survive reopening',
    (tester) async {
      await boot(tester);
      await tapAndSettle(tester, find.byTooltip('Notifications'));
      await tapAndSettle(tester, find.text('Pause push alerts'));
      await tapAndSettle(tester, find.text('Unread only'));
      expect(find.textContaining('Unread ·'), findsNWidgets(2));
      await tapAndSettle(tester, find.text('Mark all as read'));
      expect(find.text('You’re all caught up.'), findsOneWidget);
      await tapAndSettle(tester, find.text('Show all notifications'));
      expect(find.text(bitcoinTitle), findsOneWidget);
      await back(tester);
      await tapAndSettle(tester, find.byTooltip('Notifications'));
      expect(find.text('Mark all as read'), findsNothing);
      expect(
        tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        isTrue,
      );
      await tapAndSettle(tester, find.text('Pause push alerts'));
      expect(
        tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        isFalse,
      );
    },
  );

  testWidgets('inbox opens the market, remembers reads and manages alerts', (
    tester,
  ) async {
    await boot(tester);
    await tapAndSettle(tester, find.byTooltip('Notifications'));
    expect(title('Notifications'), findsOneWidget);
    expect(find.textContaining('Unread ·'), findsNWidgets(2));
    await tapAndSettle(tester, find.text(bitcoinTitle));
    expect(Get.currentRoute, Routes.marketDetailOf(bitcoin));
    await back(tester);
    expect(find.textContaining('Unread ·'), findsOneWidget);
    await tapAndSettle(tester, find.byTooltip('Manage alerts'));
    expect(title('Alerts'), findsOneWidget);
    await tapAndSettle(tester, find.byTooltip('Notifications'));
    expect(find.textContaining('Unread ·'), findsOneWidget);
  });

  testWidgets('Market detail → bell → a result alert → Alerts → delete', (
    tester,
  ) async {
    final push = FakePushService();
    addTearDown(push.close);
    await boot(tester, push: push);
    await openBitcoin(tester);

    await tapAndSettle(tester, find.byTooltip('Alerts for this market'));
    expect(title('Market alerts'), findsOneWidget);
    expect(find.text(bitcoinTitle), findsOneWidget);
    // The mock lists a big price moves alert for this market.
    expect(alertOn(tester, 'Big price moves'), isTrue);
    expect(alertOn(tester, 'Result'), isFalse);
    expect(alertOn(tester, 'Closing soon'), isFalse);

    // The first alert saved asks for notifications, once.
    await tapAndSettle(tester, find.widgetWithText(SwitchListTile, 'Result'));
    expect(alertOn(tester, 'Result'), isTrue);
    expect(push.requests, 1);

    // Alerts, from the Profile tab, lists the mock's two alerts.
    await back(tester);
    await back(tester);
    await openTab(tester, 'Profile');
    await tapAndSettle(tester, find.text('Alerts'));
    expect(title('Alerts'), findsOneWidget);
    expect(find.byTooltip('Delete alert'), findsNWidgets(2));
    await tapAndSettle(tester, find.byTooltip('Delete alert').first);

    expect(find.byTooltip('Delete alert'), findsOneWidget);
    expect(dialog.messages, contains('alerts.deleted'));
    expect(
      analytics.names,
      containsAllInOrder(<String>['alert_created', 'alert_deleted']),
    );
  });

  testWidgets('Portfolio → Invite friends → copy → leaderboard', (
    tester,
  ) async {
    await boot(tester);
    await openTab(tester, 'Portfolio');
    await tapAndSettle(tester, find.text('Invite friends'));
    expect(title('Invite friends'), findsOneWidget);

    final copied = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') copied.add(call.arguments);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await tapAndSettle(tester, find.text('Copy'));

    expect(copied, <Object?>[
      <String, Object?>{'text': 'SAMPLE7'},
    ]);
    expect(dialog.messages, contains('referral.copied'));
    expect(analytics.names, contains('invite_code_copied'));
    dialog.confirmAnswer = false;
    await tapAndSettle(tester, find.text('Replace code'));
    expect(find.text('SAMPLE7'), findsOneWidget);
    dialog.confirmAnswer = true;
    await tapAndSettle(tester, find.text('Replace code'));
    expect(find.text('DEMO0001'), findsOneWidget);
    await tapAndSettle(tester, find.byTooltip('Refresh friends'));
    expect(find.text('DEMO0001'), findsOneWidget);
    await tapAndSettle(tester, find.text('Copy'));
    expect(copied.last, {'text': 'DEMO0001'});

    await reveal(tester, find.text('Your score is hidden from friends.'));
    expect(find.text('Sample Friend A'), findsNothing);
    await tapAndSettle(tester, find.text('Share my score'));
    await reveal(tester, find.text('Sample Friend B'));
    expect(find.text('Sample Friend A'), findsOneWidget);
    expect(find.text('You'), findsOneWidget);
    await tapAndSettle(tester, find.byTooltip('Refresh friends'));
    await reveal(tester, find.text('Sample Friend B'));
    await tapAndSettle(tester, find.text('Share my score'));
    expect(find.text('Sample Friend A'), findsNothing);
    expect(find.text('Your score is hidden from friends.'), findsOneWidget);
  });

  testWidgets('Limits → every 30 minutes → the reminder after 30 minutes', (
    tester,
  ) async {
    var now = DateTime.utc(2026, 12, 12, 9);
    final reminders = TimedSessionReminderService(
      session: session,
      limits: LimitsRepositoryImpl(
        remote: LimitsRemoteDataSource(mockApiClient()),
      ),
      dialog: dialog,
      navigation: const GetNavigationService(),
      analytics: analytics,
      now: () => now,
    );
    await boot(tester, reminders: reminders);
    // Started without waiting, as InitialBinding does: its read of /limits
    // goes through Dio, which needs the test clock to move.
    unawaited(reminders.init());
    await tester.pumpAndSettle();

    await openTab(tester, 'Profile');
    await tapAndSettle(tester, find.text('Session reminders'));
    expect(title('Limits'), findsOneWidget);
    expect(reminders.minutes, isNull);
    await tapAndSettle(tester, find.text('Every 30 minutes'));
    expect(reminders.minutes, 30);

    now = now.add(const Duration(minutes: 30));
    await tester.pump(const Duration(minutes: 30));

    final reminder = dialog.confirms.single;
    expect(reminder.titleKey, 'session_reminder.title');
    expect(reminder.messageParams, <String, String>{'minutes': '30'});
    expect(analytics.names, contains('session_reminder_shown'));
    // The next reminder is due in another 30 minutes: stop it here.
    reminders.dispose();
  });
}

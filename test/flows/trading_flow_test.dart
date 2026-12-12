// An onboarded user over the dev mock API (assets/mocks): Market detail,
// Buy Yes, the trade sheet (a quick amount), confirm, the order result, the
// position, sell early, then the Portfolio tab (the settled position's
// payout) and Activity. The mock fills every order alike and holds the same
// position in every market, for the order's ticker and side.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/app/widgets/app_navigation_bar.dart';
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

const _growth = 'SAMPLE-GDP-26Q3';
const _growthTitle =
    '[Sample] Will real GDP growth be above 2% in the third quarter?';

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

  Future<void> boot(WidgetTester tester) => bootToHome(
    tester,
    TestInitialBinding(
      session: session,
      api: mockApiClient(),
      biometrics: FakeBiometricService(),
      dialog: dialog,
      analytics: analytics,
      realtime: FakeRealtimeService(status: RealtimeStatus.live),
    ),
  );

  Finder title(String text) =>
      find.descendant(of: find.byType(AppBar), matching: find.text(text));

  Future<void> reveal(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(
      finder,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
  }

  /// Every event since onboarding ended.
  List<String> tradingEvents() => analytics.names
      .skipWhile((name) => name != 'disclosures_accepted')
      .skip(1)
      .toList();

  testWidgets('buy Yes, sell early, then the portfolio and activity', (
    tester,
  ) async {
    await boot(tester);

    // Market detail, from Home's featured market.
    await tapAndSettle(tester, find.text(bitcoinTitle));
    expect(Get.currentRoute, Routes.marketDetailOf(bitcoin));

    // The trade sheet opens on Yes; a quick amount fills in the summary.
    await tapAndSettle(tester, find.text('Buy Yes'));
    expect(Get.currentRoute, Routes.tradeSheetOf(bitcoin));
    expect(title('Trade'), findsOneWidget);
    await tapAndSettle(tester, find.text('50 points'));
    await tapAndSettle(tester, find.text('Buy Yes'));

    // The order result replaced the sheet.
    expect(Get.currentRoute, Routes.orderResult);
    expect(title('Order filled'), findsOneWidget);
    expect(find.text('You bought 100 Yes shares'), findsOneWidget);
    expect(find.text(bitcoinTitle), findsOneWidget);
    await tapAndSettle(tester, find.text('View position'));

    // The position replaced the order result; selling asks first.
    expect(Get.currentRoute, Routes.positionOf(bitcoin));
    expect(title('Position'), findsOneWidget);
    await tapAndSettle(tester, find.text('Sell early'));
    expect(dialog.confirms.single.titleKey, 'position.sell_title');
    expect(dialog.confirms.single.messageParams, <String, String>{
      'value': '43 points',
    });
    expect(find.text('Position sold'), findsOneWidget);
    await tapAndSettle(tester, find.text('Done'));

    // Back on Market detail, then Home, and the Portfolio tab.
    expect(Get.currentRoute, Routes.marketDetailOf(bitcoin));
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(Get.currentRoute, Routes.home);
    await tapAndSettle(
      tester,
      find.descendant(
        of: find.byType(AppNavigationBar),
        matching: find.text('Portfolio'),
      ),
    );
    expect(Get.currentRoute, Routes.portfolio);
    expect(Get.key.currentState!.canPop(), isFalse);
    expect(find.text('9,979.60 points'), findsOneWidget);
    expect(find.text('0.16'), findsOneWidget);
    await reveal(tester, find.text(inflationTitle));

    // The settled position opens its payout; Done comes back.
    await tapAndSettle(tester, find.text('Settled'));
    await reveal(tester, find.text(_growthTitle));
    await tapAndSettle(tester, find.text(_growthTitle));
    expect(Get.currentRoute, Routes.payoutOf(_growth));
    expect(find.text('Your Yes forecast was right.'), findsOneWidget);
    await reveal(tester, find.text('Done'));
    await tapAndSettle(tester, find.text('Done'));
    expect(Get.currentRoute, Routes.portfolio);

    // Activity: the history, newest first, down to the starting points.
    await tester.scrollUntilVisible(
      find.text('Activity'),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    await tapAndSettle(tester, find.text('Activity'));
    expect(Get.currentRoute, Routes.activity);
    expect(find.text('Statements come with real-money trading.'), findsOne);
    expect(find.text('Sold No'), findsOneWidget);
    await reveal(tester, find.text('Starting points'));

    expect(tradingEvents(), <String>[
      'market_viewed',
      'trade_sheet_opened',
      'practice_order_placed',
      'position_closed',
      'portfolio_viewed',
    ]);
  });
}

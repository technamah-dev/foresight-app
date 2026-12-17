// An onboarded user over the dev mock API (assets/mocks), which filters by
// category and search text as the BFF does: Home, the Markets list (search,
// filter), Market detail (a range, a live tick), then Buy Yes opens the
// trade sheet. The trading flow goes on from there.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/app/widgets/app_navigation_bar.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/market_tick.dart';
import 'package:foresight/data/models/price.dart';
import 'package:foresight/data/realtime/realtime_service.dart';
import 'package:foresight/modules/markets/markets_view_model.dart';
import 'package:get/get.dart';

import '../helpers/fake_biometric_service.dart';
import '../helpers/fake_dialog_service.dart';
import '../helpers/fake_realtime_service.dart';
import '../helpers/fake_session_manager.dart';
import '../helpers/flow_harness.dart';
import '../helpers/mock_api_client.dart';
import '../helpers/recording_analytics_service.dart';
import '../helpers/test_initial_binding.dart';

const filmTitle = "[Sample] Will 'Paper Lanterns' win Best Picture?";
const snowTitle =
    '[Sample] Will New York City get 6 inches of snow in January?';

void main() {
  late FakeSessionManager session;
  late FakeRealtimeService realtime;
  late RecordingAnalyticsService analytics;

  setUp(() {
    // A restored session: the dev mock still reports the disclosures as not
    // accepted, so Launch sends the user through the region check first.
    session = FakeSessionManager()
      ..isAuthenticated = true
      ..hasAcceptedCurrentDisclosures = true;
    realtime = FakeRealtimeService(status: RealtimeStatus.live);
    analytics = RecordingAnalyticsService();
  });

  tearDown(() async {
    Get.reset();
    await session.close();
  });

  Future<void> tap(WidgetTester tester, Finder finder) =>
      tapAndSettle(tester, finder);

  Future<void> boot(WidgetTester tester) => bootToHome(
    tester,
    TestInitialBinding(
      session: session,
      api: mockApiClient(),
      biometrics: FakeBiometricService(),
      dialog: FakeDialogService(),
      analytics: analytics,
      realtime: realtime,
    ),
  );

  /// Every event since onboarding ended.
  List<String> marketEvents() => analytics.names
      .skipWhile((name) => name != 'disclosures_accepted')
      .skip(1)
      .toList();

  testWidgets('Home, then Markets (search, filter), then Market detail (a '
      'range, a live tick), then Buy Yes', (tester) async {
    await boot(tester);

    // Home: Bitcoin trades the most in 24 hours, so it is featured.
    expect(find.text('Featured'), findsOneWidget);
    expect(find.text(bitcoinTitle), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text(filmTitle),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text(inflationTitle, skipOffstage: false), findsOneWidget);

    await tap(
      tester,
      find.descendant(
        of: find.byType(AppNavigationBar),
        matching: find.text('Markets'),
      ),
    );
    expect(Get.currentRoute, Routes.markets);
    expect(Get.key.currentState!.canPop(), isFalse);
    // The second page loads by itself at the end of the first.
    await tester.scrollUntilVisible(
      find.text(snowTitle),
      200,
      scrollable: find.byType(Scrollable).last,
    );

    await tester.enterText(find.byType(TextField), 'bitcoin');
    await tester.pump(MarketsViewModel.searchDebounce);
    await tester.pumpAndSettle();
    expect(find.text(bitcoinTitle), findsOneWidget);
    expect(find.text(inflationTitle), findsNothing);
    expect(find.text(snowTitle), findsNothing);

    await tap(tester, find.widgetWithText(ChoiceChip, 'Crypto'));
    expect(find.text(bitcoinTitle), findsOneWidget);

    await tap(tester, find.text(bitcoinTitle));
    expect(Get.currentRoute, Routes.marketDetailOf(bitcoin));
    expect(find.text('28% chance'), findsOneWidget);
    expect(find.text('▼ 3'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('^Chance over the last week: ')),
      findsOneWidget,
    );

    await tap(tester, find.text('1M'));
    expect(
      find.bySemanticsLabel(RegExp('^Chance over the last month: ')),
      findsOneWidget,
    );

    realtime.emit(MarketTick(ticker: bitcoin, lastPrice: Price(3500)));
    await tester.pump();
    await tester.pump();
    // The range tabs scrolled the chance line up; scroll back to it.
    await tester.scrollUntilVisible(
      find.text('35% chance'),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('35% chance'), findsOneWidget);

    expect(realtime.listening, contains(bitcoin));
    await tap(tester, find.text('Buy Yes'));
    expect(Get.currentRoute, Routes.tradeSheetOf(bitcoin));
    // Covered pages listen to nothing (Sprint 19).
    expect(realtime.listening, isEmpty);
    expect(Get.arguments, MarketSide.yes);
    expect(find.widgetWithText(AppBar, 'Trade'), findsOneWidget);
    expect(find.text(bitcoinTitle), findsOneWidget);

    // Back on Market detail, the market is read again (Sprint 19): no ticks
    // reached it while the trade sheet covered it, so the server's price
    // replaces the last tick.
    Get.back<Object?>();
    await tester.pumpAndSettle();
    expect(Get.currentRoute, Routes.marketDetailOf(bitcoin));
    expect(find.text('28% chance'), findsOneWidget);
    expect(find.text('35% chance'), findsNothing);
    expect(realtime.listening, <String>{bitcoin});

    expect(marketEvents(), <String>[
      'markets_searched',
      'markets_filtered',
      'market_viewed',
      'chart_range_selected',
      'trade_sheet_opened',
    ]);
  });

  testWidgets("Home's category shortcut opens Markets filtered", (
    tester,
  ) async {
    await boot(tester);

    await tap(tester, find.widgetWithText(ChoiceChip, 'Economy'));

    expect(Get.currentRoute, Routes.markets);
    expect(Get.key.currentState!.canPop(), isFalse);
    expect(
      tester
          .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Economy'))
          .selected,
      isTrue,
    );
    expect(find.text(inflationTitle), findsOneWidget);
    expect(find.text(bitcoinTitle), findsNothing);
    expect(marketEvents(), <String>['markets_filtered']);
  });

  testWidgets('a link to a ticker that is not one says so', (tester) async {
    await boot(tester);

    unawaited(Get.toNamed<Object?>(Routes.marketDetailOf('not-a-ticker')));
    await tester.pumpAndSettle();
    expect(find.text('Market not found'), findsOneWidget);

    await tap(tester, find.text('Browse markets'));
    expect(Get.currentRoute, Routes.markets);
    expect(Get.key.currentState!.canPop(), isFalse);
    expect(marketEvents(), isEmpty);
  });
}

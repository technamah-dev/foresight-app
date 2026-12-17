import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/app/startup/push_notifications.dart';
import 'package:foresight/app/widgets/state_views.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/services/analytics_service.dart';
import 'package:foresight/core/services/dialog_service.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/core/services/push_service.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/alert.dart';
import 'package:foresight/data/models/device.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/repositories/alerts_repository.dart';
import 'package:foresight/data/repositories/market_repository.dart';
import 'package:foresight/modules/market_alerts/market_alerts_binding.dart';
import 'package:foresight/modules/market_alerts/market_alerts_view.dart';
import 'package:foresight/modules/market_alerts/market_alerts_view_model.dart';
import 'package:get/get.dart';

import '../../helpers/fake_dialog_service.dart';
import '../../helpers/fake_engagement_repositories.dart';
import '../../helpers/fake_market_repository.dart';
import '../../helpers/fake_navigation_service.dart';
import '../../helpers/fake_push_service.dart';
import '../../helpers/fake_session_manager.dart';
import '../../helpers/fake_session_service.dart';
import '../../helpers/recording_analytics_service.dart';
import '../../helpers/screen_harness.dart';
import '../alerts/alerts_view_model_test.dart' show sampleAlerts;
import '../market_detail/market_detail_view_model_test.dart'
    show detail, ticker;

const _off = "Notifications are off, so alerts can't reach you.";

void main() {
  late FakeAlertsRepository alerts;
  late FakeSessionService session;
  late FakePushService push;
  late FakeNavigationService navigation;
  late FakeDialogService dialog;
  late FakeMarketRepository markets;

  setUp(() {
    alerts = FakeAlertsRepository(sampleAlerts());
    session = FakeSessionService(isAuthenticated: true, isPro: true);
    push = FakePushService(permitted: true);
    navigation = FakeNavigationService();
    dialog = FakeDialogService();
    markets = FakeMarketRepository()
      ..onDetail = ((_) => Ok<MarketDetail>(detail()));
  });

  tearDown(() async {
    Get.reset();
    await push.close();
  });

  Future<void> open(WidgetTester tester, {double textScale = 1}) async {
    Get.put<MarketAlertsViewModel>(
      MarketAlertsViewModel(
        ticker: ticker,
        alerts: alerts,
        markets: markets,
        session: session,
        push: push,
        registerDevice: () async {},
        navigation: navigation,
        dialog: dialog,
        analytics: RecordingAnalyticsService(),
      ),
    );
    await pumpScreen(tester, const MarketAlertsView(), textScale: textScale);
    await tester.pump();
  }

  /// Scrolls until [finder] is wholly on screen, so a tap lands on it.
  Future<void> reveal(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(
      finder,
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(finder);
    await tester.pump();
  }

  testWidgets('the switches, custom alerts and the Add form', (tester) async {
    final handle = tester.ensureSemantics();
    await open(tester);

    expect(find.text('Market alerts'), findsOneWidget);
    expect(find.text(detail().market.title), findsOneWidget);
    expect(
      tester
          .widget<SwitchListTile>(
            find.widgetWithText(SwitchListTile, 'Big price moves'),
          )
          .value,
      isTrue,
    );
    expect(
      tester
          .widget<SwitchListTile>(find.widgetWithText(SwitchListTile, 'Result'))
          .value,
      isFalse,
    );
    expect(find.text('Closing soon'), findsOneWidget);
    expect(find.text(_off), findsNothing);
    await reveal(tester, find.text('Yes at 60 or more'));
    expect(find.text('Custom alerts'), findsOneWidget);
    expect(find.text('Yes at or above'), findsOneWidget);
    expect(find.text('Yes price'), findsOneWidget);
    await expectAccessibleScreen(tester);
    handle.dispose();
  });

  testWidgets('a switch turns its alert on', (tester) async {
    await open(tester);

    await tester.tap(find.text('Result'));
    await tester.pump();

    expect(alerts.calls.last, 'create $ticker result');
    expect(
      tester
          .widget<SwitchListTile>(find.widgetWithText(SwitchListTile, 'Result'))
          .value,
      isTrue,
    );
  });

  testWidgets('Add sets an alert at the price typed', (tester) async {
    await open(tester);

    await reveal(tester, find.text('Yes at or below'));
    await tester.tap(find.text('Yes at or below'));
    await tester.enterText(find.byType(TextField), '40');
    await reveal(tester, find.text('Add alert'));
    await tester.tap(find.text('Add alert'));
    await tester.pump();
    await reveal(tester, find.text('Yes at 40 or less'));

    expect(alerts.calls.last, 'create $ticker price_below');
    expect(dialog.messages, <String>['market_alerts.added']);
  });

  testWidgets("the keyboard's done key adds it too", (tester) async {
    await open(tester);

    await reveal(tester, find.byType(TextField));
    await tester.enterText(find.byType(TextField), '70');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();

    expect(alerts.calls.last, 'create $ticker price_above');
  });

  testWidgets('Delete removes a custom alert', (tester) async {
    await open(tester);

    await reveal(tester, find.byTooltip('Delete alert'));
    await tester.tap(find.byTooltip('Delete alert'));
    await tester.pump();

    expect(find.text('Yes at 60 or more'), findsNothing);
    expect(dialog.messages, <String>['alerts.deleted']);
  });

  testWidgets('without Pro: a note that opens Pro', (tester) async {
    session.isPro = false;
    await open(tester);

    await reveal(tester, find.text('Get Pro'));
    expect(
      find.text('Alerts at a price you choose come with Pro.'),
      findsOneWidget,
    );
    expect(find.text('Add alert'), findsNothing);
    await tester.tap(find.text('Get Pro'));
    await tester.pump();

    expect(navigation.calls.single.route, Routes.pro);
  });

  testWidgets('notifications off: the note, with Turn on', (tester) async {
    push.permitted = false;
    await open(tester);
    expect(find.text(_off), findsOneWidget);

    await tester.tap(find.text('Turn on'));
    await tester.pump();

    expect(push.requests, 1);
    expect(find.text(_off), findsNothing);
  });

  testWidgets('a failure can be tried again', (tester) async {
    alerts.listFailure = const NetworkFailure();
    await open(tester);
    expect(find.byType(ErrorView), findsOneWidget);

    alerts.listFailure = null;
    await tester.tap(find.text('Try again'));
    await tester.pump();

    expect(find.text('Big price moves'), findsOneWidget);
  });

  testWidgets('at 200% text, with both notes, all of it can be reached', (
    tester,
  ) async {
    session.isPro = false;
    push.permitted = false;
    await open(tester, textScale: 2);

    expect(find.text(_off), findsOneWidget);
    await reveal(tester, find.text('Get Pro'));
    await reveal(tester, find.text('Yes at 60 or more'));

    expect(tester.takeException(), isNull);
  });

  testWidgets('MarketAlertsBinding drops a route without a market ticker', (
    tester,
  ) async {
    final manager = FakeSessionManager();
    addTearDown(manager.close);
    Get
      ..put<AlertsRepository>(alerts)
      ..put<MarketRepository>(markets)
      ..put<SessionService>(session)
      ..put<PushService>(push)
      ..put<DeviceRegistration>(
        DeviceRegistration(
          session: manager,
          push: push,
          alerts: alerts,
          platform: DevicePlatform.android,
        ),
      )
      ..put<NavigationService>(navigation)
      ..put<DialogService>(dialog)
      ..put<AnalyticsService>(RecordingAnalyticsService());
    MarketAlertsBinding().dependencies();

    expect(Get.find<MarketAlertsViewModel>().ticker, isNull);
  });

  testWidgets('a market ticker in the route reaches the view model', (
    tester,
  ) async {
    final manager = FakeSessionManager();
    addTearDown(manager.close);
    Get
      ..put<AlertsRepository>(alerts)
      ..put<MarketRepository>(markets)
      ..put<SessionService>(session)
      ..put<PushService>(push)
      ..put<DeviceRegistration>(
        DeviceRegistration(
          session: manager,
          push: push,
          alerts: alerts,
          platform: DevicePlatform.android,
        ),
      )
      ..put<NavigationService>(navigation)
      ..put<DialogService>(dialog)
      ..put<AnalyticsService>(RecordingAnalyticsService());
    await tester.pumpWidget(
      GetMaterialApp(
        initialRoute: '/start',
        getPages: <GetPage<Object?>>[
          GetPage<Object?>(name: '/start', page: SizedBox.new),
          GetPage<Object?>(
            name: Routes.marketAlerts,
            page: MarketAlertsView.new,
            binding: MarketAlertsBinding(),
          ),
        ],
      ),
    );
    unawaited(Get.toNamed<Object?>(Routes.marketAlertsOf(ticker)));
    await tester.pumpAndSettle();

    final viewModel = Get.find<MarketAlertsViewModel>();
    expect(viewModel.ticker, ticker);
    expect(alerts.calls, <String>['alerts']);
  });

  for (final scale in <double>[1, 2]) {
    testWidgets('a failed pull to refresh keeps the switches at ${scale}x', (
      tester,
    ) async {
      await open(tester, textScale: scale);
      alerts.listFailure = const NetworkFailure();
      await tester.fling(
        find.byType(Scrollable).first,
        const Offset(0, 400),
        1000,
      );
      await tester.pumpAndSettle();

      expect(find.text('This may be out of date.'), findsOneWidget);
      expect(
        Get.find<MarketAlertsViewModel>().state.value,
        isA<ViewData<List<Alert>>>(),
      );
      expect(tester.takeException(), isNull);
      await expectAccessibleScreen(tester);

      alerts.listFailure = null;
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('This may be out of date.'), findsNothing);
    });
  }
}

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
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/datasources/mock/mock_library.dart';
import 'package:foresight/data/datasources/remote/notices_remote_data_source.dart';
import 'package:foresight/data/datasources/remote/watchlist_remote_data_source.dart';
import 'package:foresight/data/models/alert.dart';
import 'package:foresight/data/models/device.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/repositories/alerts_repository.dart';
import 'package:foresight/data/repositories/impl/library_repository_impl.dart';
import 'package:foresight/data/repositories/market_repository.dart';
import 'package:foresight/modules/alerts/alerts_binding.dart';
import 'package:foresight/modules/alerts/alerts_view.dart';
import 'package:foresight/modules/alerts/alerts_view_model.dart';
import 'package:foresight/modules/library/library_page.dart';
import 'package:get/get.dart';

import '../../helpers/fake_dialog_service.dart';
import '../../helpers/fake_engagement_repositories.dart';
import '../../helpers/fake_market_repository.dart';
import '../../helpers/fake_navigation_service.dart';
import '../../helpers/fake_push_service.dart';
import '../../helpers/fake_session_manager.dart';
import '../../helpers/recording_analytics_service.dart';
import '../../helpers/recording_api_client.dart';
import '../../helpers/screen_harness.dart';
import '../market_detail/market_detail_view_model_test.dart'
    show detail, ticker;
import 'alerts_view_model_test.dart' show sampleAlerts;

/// Answers the list only when [answer] completes.
class _SlowList extends FakeAlertsRepository {
  _SlowList() : super(sampleAlerts());

  final Completer<void> answer = Completer<void>();

  @override
  Future<Result<List<Alert>>> alerts() =>
      answer.future.then((_) => super.alerts());
}

const _off = "Notifications are off, so alerts can't reach you.";

void main() {
  late FakeAlertsRepository alerts;
  late FakePushService push;
  late FakeNavigationService navigation;
  late FakeDialogService dialog;

  setUp(() {
    alerts = FakeAlertsRepository(sampleAlerts());
    push = FakePushService(permitted: true);
    navigation = FakeNavigationService();
    dialog = FakeDialogService();
  });

  tearDown(() async {
    Get.reset();
    await push.close();
  });

  Future<void> open(WidgetTester tester, {double textScale = 1}) async {
    Get.put<AlertsViewModel>(
      AlertsViewModel(
        alerts: alerts,
        markets: FakeMarketRepository()
          ..onDetail = ((_) => Ok<MarketDetail>(detail())),
        push: push,
        registerDevice: () async {},
        navigation: navigation,
        dialog: dialog,
        analytics: RecordingAnalyticsService(),
      ),
    );
    await pumpScreen(tester, const AlertsView(), textScale: textScale);
    await tester.pump();
  }

  testWidgets('each alert with its market and what it watches', (tester) async {
    final handle = tester.ensureSemantics();
    await open(tester);

    expect(find.text('Alerts'), findsOneWidget);
    expect(find.text(detail().market.title), findsNWidgets(2));
    expect(find.text('Big price moves'), findsOneWidget);
    expect(find.text('Yes at 60 or more'), findsOneWidget);
    expect(find.text(_off), findsNothing);
    await expectAccessibleScreen(tester);
    handle.dispose();
  });

  testWidgets('a tap opens the market; Delete removes the alert', (
    tester,
  ) async {
    await open(tester);

    await tester.tap(find.text('Big price moves'));
    expect(navigation.calls.single.route, Routes.marketDetailOf(ticker));
    await tester.tap(find.byTooltip('Delete alert').first);
    await tester.pump();

    expect(find.text('Big price moves'), findsNothing);
    expect(find.text('Yes at 60 or more'), findsOneWidget);
    expect(dialog.messages, <String>['alerts.deleted']);
  });

  testWidgets('notifications off: a note with Turn on', (tester) async {
    push.permitted = false;
    await open(tester);
    expect(find.text(_off), findsOneWidget);

    await tester.tap(find.text('Turn on'));
    await tester.pump();

    expect(push.requests, 1);
    expect(find.text(_off), findsNothing);
  });

  testWidgets('no alerts: Browse markets', (tester) async {
    alerts.stored.clear();
    await open(tester);

    expect(find.text('No alerts yet'), findsOneWidget);
    await tester.tap(find.text('Browse markets'));

    expect(navigation.calls.single.route, Routes.markets);
  });

  testWidgets('loading, then a failure that can be tried again', (
    tester,
  ) async {
    final slow = _SlowList()..listFailure = const NetworkFailure();
    alerts = slow;
    await open(tester);
    expect(find.byType(LoadingView), findsOneWidget);

    slow.answer.complete();
    await tester.pump();
    expect(find.byType(ErrorView), findsOneWidget);
    slow.listFailure = null;
    await tester.tap(find.text('Try again'));
    await tester.pump();

    expect(find.text('Big price moves'), findsOneWidget);
  });

  testWidgets('at 200% text the last alert can be reached', (tester) async {
    await open(tester, textScale: 2);

    await tester.scrollUntilVisible(
      find.text('Yes at 60 or more'),
      120,
      scrollable: find.byType(Scrollable).first,
    );

    expect(tester.takeException(), isNull);
  });

  for (final page in [LibraryPage.inbox, LibraryPage.saved]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('$page remains accessible at $scale text', (tester) async {
        final session = FakeSessionManager();
        addTearDown(session.close);
        final library = MockLibrary(session);
        await library.setSaved(ticker, saved: true);
        Get.put<AlertsViewModel>(
          AlertsViewModel(
            alerts: alerts,
            markets: FakeMarketRepository()
              ..onDetail = ((_) => Ok<MarketDetail>(detail())),
            push: push,
            registerDevice: () async {},
            navigation: navigation,
            dialog: dialog,
            analytics: RecordingAnalyticsService(),
            library: library,
            initial: page,
          ),
        );
        await pumpScreen(tester, const AlertsView(), textScale: scale);
        await tester.pumpAndSettle();
        expect(find.text(detail().market.title), findsWidgets);
        await tester.scrollUntilVisible(
          find.text('Powered by Kalshi Research'),
          120,
          scrollable: find.byType(Scrollable).last,
        );
        expect(find.text('Powered by Kalshi Research'), findsOneWidget);
        await expectAccessibleScreen(tester);
      });
    }
  }

  for (final page in [LibraryPage.inbox, LibraryPage.saved]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('$page keeps its list after a failed refresh at $scale', (
        tester,
      ) async {
        var offline = false;
        final api = RecordingApiClient((call) {
          if (offline) throw const FormatException();
          return call.path.contains('watchlist')
              ? {
                  'tickers': [ticker],
                }
              : {
                  'pushPaused': false,
                  'items': [
                    {
                      'id': 'n1',
                      'ticker': ticker,
                      'type': 'result',
                      'read': true,
                      'createdAt': '2026-12-16T00:00:00Z',
                    },
                  ],
                };
        });
        Get.put<AlertsViewModel>(
          AlertsViewModel(
            alerts: alerts,
            markets: FakeMarketRepository()
              ..onDetail = ((_) => Ok<MarketDetail>(detail())),
            push: push,
            registerDevice: () async {},
            navigation: navigation,
            dialog: dialog,
            analytics: RecordingAnalyticsService(),
            library: LibraryRepositoryImpl(
              WatchlistRemoteDataSource(api),
              NoticesRemoteDataSource(api),
            ),
            initial: page,
          ),
        );
        await pumpScreen(tester, const AlertsView(), textScale: scale);
        await tester.pumpAndSettle();

        offline = true;
        await tester.fling(
          find.byType(Scrollable).first,
          const Offset(0, 400),
          1000,
        );
        await tester.pumpAndSettle();
        expect(find.text('This may be out of date.'), findsOneWidget);
        final kept = Get.find<AlertsViewModel>();
        expect(
          page == LibraryPage.saved ? kept.saved.value : kept.inbox.value,
          isA<ViewData<Object>>(),
        );
        expect(tester.takeException(), isNull);
        await expectAccessibleScreen(tester);

        offline = false;
        await tester.tap(find.text('Try again'));
        await tester.pumpAndSettle();
        expect(find.text('This may be out of date.'), findsNothing);
      });
    }
  }

  testWidgets('AlertsBinding builds the view model', (tester) async {
    final session = FakeSessionManager();
    addTearDown(session.close);
    Get
      ..put<AlertsRepository>(alerts)
      ..put<MarketRepository>(FakeMarketRepository())
      ..put<PushService>(push)
      ..put<DeviceRegistration>(
        DeviceRegistration(
          session: session,
          push: push,
          alerts: alerts,
          platform: DevicePlatform.android,
        ),
      )
      ..put<NavigationService>(navigation)
      ..put<DialogService>(dialog)
      ..put<AnalyticsService>(RecordingAnalyticsService());
    AlertsBinding().dependencies();

    expect(Get.find<AlertsViewModel>(), isA<AlertsViewModel>());
  });
}

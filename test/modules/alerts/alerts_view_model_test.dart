import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/services/analytics_service.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/datasources/remote/notices_remote_data_source.dart';
import 'package:foresight/data/datasources/remote/watchlist_remote_data_source.dart';
import 'package:foresight/data/models/alert.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/market_notice.dart';
import 'package:foresight/data/models/price.dart';
import 'package:foresight/data/repositories/impl/library_repository_impl.dart';
import 'package:foresight/data/repositories/library_repository.dart';
import 'package:foresight/modules/alerts/alerts_view_model.dart';
import 'package:foresight/modules/library/library_page.dart';

import '../../helpers/fake_dialog_service.dart';
import '../../helpers/fake_engagement_repositories.dart';
import '../../helpers/fake_market_repository.dart';
import '../../helpers/fake_navigation_service.dart';
import '../../helpers/fake_push_service.dart';
import '../../helpers/recording_analytics_service.dart';
import '../../helpers/recording_api_client.dart';
import '../market_detail/market_detail_view_model_test.dart'
    show detail, ticker;

/// One standard and one custom alert on the sample market.
List<Alert> sampleAlerts() => <Alert>[
  Alert(
    id: 'alr_1',
    ticker: ticker,
    type: AlertType.priceMove,
    createdAt: DateTime.utc(2026, 12),
  ),
  Alert(
    id: 'alr_2',
    ticker: ticker,
    type: AlertType.priceAbove,
    threshold: Price(6000),
    createdAt: DateTime.utc(2026, 12, 2),
  ),
];

/// Holds deletes until [gate] completes.
class SlowDeletes extends FakeAlertsRepository {
  SlowDeletes(super.alerts);

  final Completer<void> gate = Completer<void>();

  @override
  Future<Result<void>> delete(String id) =>
      gate.future.then((_) => super.delete(id));
}

void main() {
  late FakeAlertsRepository alerts;
  late FakeMarketRepository markets;
  late FakePushService push;
  late FakeNavigationService navigation;
  late FakeDialogService dialog;
  late RecordingAnalyticsService analytics;
  late int registered;

  setUp(() {
    alerts = FakeAlertsRepository(sampleAlerts());
    markets = FakeMarketRepository()
      ..onDetail = ((_) => Ok<MarketDetail>(detail()));
    push = FakePushService(permitted: true);
    navigation = FakeNavigationService();
    dialog = FakeDialogService();
    analytics = RecordingAnalyticsService();
    registered = 0;
  });

  tearDown(() => push.close());

  AlertsViewModel make({LibraryRepository? library}) => AlertsViewModel(
    library: library,
    alerts: alerts,
    markets: markets,
    push: push,
    registerDevice: () async => registered++,
    navigation: navigation,
    dialog: dialog,
    analytics: analytics,
  );

  test(
    'watchlist search uses titles as they arrive and falls back to tickers',
    () async {
      final model = make();
      addTearDown(model.onClose);
      const data = ['ZED', 'ABC', 'FOO'];
      model.query.value = '  aBc ';
      expect(model.visibleMarkets(data), ['ABC']);
      model.query.value = 'SAMPLE INDEX';
      expect(model.visibleMarkets(data), isEmpty);
      model.titles.load(['ZED', 'FOO']);
      await pumpEventQueue();
      expect(model.visibleMarkets(data), ['ZED', 'FOO']);
      model.clearSearch();
      model.order.value = WatchlistOrder.title;
      expect(model.visibleMarkets(data), ['ABC', 'FOO', 'ZED']);
      model.order.value = WatchlistOrder.oldest;
      expect(model.visibleMarkets(data), ['FOO', 'ABC', 'ZED']);
      model.order.value = WatchlistOrder.newest;
      expect(model.visibleMarkets(data), ['ZED', 'ABC', 'FOO']);
      expect(markets.detailCalls, hasLength(2));
    },
  );

  List<String> shownIds(AlertsViewModel viewModel) =>
      switch (viewModel.state.value) {
        ViewData(:final data) => <String>[for (final a in data) a.id],
        _ => const <String>[],
      };

  test(
    'failed pause and receipt leave confirmed state available for retry',
    () async {
      final api = RecordingApiClient((call) {
        if (call.method == 'GET') {
          return {
            'pushPaused': false,
            'items': [
              {
                'id': 'n1',
                'ticker': ticker,
                'type': 'result',
                'read': false,
                'createdAt': '2026-12-16T00:00:00Z',
              },
            ],
          };
        }
        throw const FormatException();
      });
      final model = make(
        library: LibraryRepositoryImpl(
          WatchlistRemoteDataSource(api),
          NoticesRemoteDataSource(api),
        ),
      );
      addTearDown(model.onClose);
      await model.show(LibraryPage.inbox);
      await model.updateInbox(paused: true);
      await model.updateInbox();
      expect(dialog.messages, hasLength(2));
      expect(model.pushPaused.value, isFalse);
      expect(
        (model.inbox.value as ViewData<List<MarketNotice>>).data.single.read,
        isFalse,
      );
      api.respond = (_) => null;
      await Future.wait([
        model.updateInbox(paused: true),
        model.updateInbox(paused: true),
      ]);
      expect(api.calls, hasLength(4));
      expect(model.pushPaused.value, isTrue);
      await model.updateInbox();
      expect(
        (model.inbox.value as ViewData<List<MarketNotice>>).data.single.read,
        isTrue,
      );
    },
  );

  test("the alerts, with each market's title read once", () async {
    final viewModel = make()..onReady();
    await pumpEventQueue();

    expect(shownIds(viewModel), <String>['alr_1', 'alr_2']);
    expect(viewModel.titles.of(ticker), detail().market.title);
    expect(markets.detailCalls, hasLength(1));
    expect(viewModel.notificationsOn.value, isTrue);
    viewModel.onClose();
  });

  test('no alerts: empty, with Browse markets', () async {
    alerts.stored.clear();
    final viewModel = make()..onReady();
    await pumpEventQueue();
    viewModel.browseMarkets();

    expect(viewModel.state.value, isA<ViewEmpty<List<Alert>>>());
    expect(navigation.calls.single.method, 'offAllNamed');
    expect(navigation.calls.single.route, Routes.markets);
  });

  test('a failed read can be tried again', () async {
    alerts.listFailure = const NetworkFailure();
    final viewModel = make()..onReady();
    await pumpEventQueue();
    expect(viewModel.state.value, isA<ViewFailure<List<Alert>>>());

    alerts.listFailure = null;
    await viewModel.load();

    expect(shownIds(viewModel), <String>['alr_1', 'alr_2']);
  });

  test('notifications off: Turn on asks, and sends the token', () async {
    push.permitted = false;
    final viewModel = make()..onReady();
    await pumpEventQueue();
    expect(viewModel.notificationsOn.value, isFalse);

    await viewModel.turnOnNotifications();

    expect(push.requests, 1);
    expect(viewModel.notificationsOn.value, isTrue);
    expect(registered, 1);
    expect(dialog.messages, isEmpty);
  });

  test('refused: the note stays and says where to turn them on', () async {
    push
      ..permitted = false
      ..grantOnRequest = false;
    final viewModel = make()..onReady();
    await pumpEventQueue();

    await viewModel.turnOnNotifications();

    expect(viewModel.notificationsOn.value, isFalse);
    expect(registered, 0);
    expect(dialog.messages, <String>['alerts.notifications_refused']);
  });

  test('Delete removes the alert and says so', () async {
    final viewModel = make()..onReady();
    await pumpEventQueue();

    await viewModel.delete(sampleAlerts().first);

    expect(alerts.calls, contains('delete alr_1'));
    expect(shownIds(viewModel), <String>['alr_2']);
    expect(analytics.events.single, isA<AlertDeleted>());
    expect(analytics.events.single.parameters, <String, Object>{
      'type': 'price_move',
    });
    expect(dialog.messages, <String>['alerts.deleted']);

    await viewModel.delete(sampleAlerts().last);
    expect(viewModel.state.value, isA<ViewEmpty<List<Alert>>>());
  });

  test('a failed delete keeps the alert and says why', () async {
    alerts.deleteFailure = const NetworkFailure();
    final viewModel = make()..onReady();
    await pumpEventQueue();

    await viewModel.delete(sampleAlerts().first);

    expect(shownIds(viewModel), <String>['alr_1', 'alr_2']);
    expect(dialog.messages, <String>[const NetworkFailure().messageKey]);
    expect(analytics.events, isEmpty);
    expect(viewModel.deleting, isEmpty);
  });

  test('a second Delete while one is on its way is ignored', () async {
    final slow = SlowDeletes(sampleAlerts());
    alerts = slow;
    final viewModel = make()..onReady();
    await pumpEventQueue();

    final first = viewModel.delete(sampleAlerts().first);
    final second = viewModel.delete(sampleAlerts().first);
    expect(viewModel.deleting, <String>{'alr_1'});
    slow.gate.complete();
    await Future.wait(<Future<void>>[first, second]);

    expect(slow.calls.where((call) => call.startsWith('delete')), hasLength(1));
  });

  test('a tap opens the market', () {
    make().openMarket(sampleAlerts().last);

    expect(navigation.calls.single.route, Routes.marketDetailOf(ticker));
  });

  test('closed: late answers change nothing', () async {
    final viewModel = make()
      ..onReady()
      ..onClose();
    await pumpEventQueue();

    expect(viewModel.state.value, isA<ViewLoading<List<Alert>>>());
    await viewModel.turnOnNotifications();
    await viewModel.delete(sampleAlerts().first);
    expect(dialog.messages, isEmpty);
    expect(registered, 0);

    make()
      ..onClose()
      ..onReady();
    await pumpEventQueue();
    expect(alerts.calls.where((call) => call == 'alerts'), hasLength(1));
  });

  group('refresh keeps what is on screen (Sprint 18)', () {
    test('the alert rules stay, marked stale, until a reload works', () async {
      final viewModel = make()..onReady();
      addTearDown(viewModel.onClose);
      await pumpEventQueue();

      alerts.listFailure = const NetworkFailure();
      final reload = viewModel.load();
      expect(shownIds(viewModel), <String>['alr_1', 'alr_2']);
      await reload;
      expect(shownIds(viewModel), <String>['alr_1', 'alr_2']);
      expect(viewModel.stale.value, isTrue);

      alerts.listFailure = null;
      await viewModel.load();
      expect(viewModel.stale.value, isFalse);
    });

    test('the watchlist and inbox stay, each with its own notice', () async {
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
      final model = make(
        library: LibraryRepositoryImpl(
          WatchlistRemoteDataSource(api),
          NoticesRemoteDataSource(api),
        ),
      );
      addTearDown(model.onClose);
      await model.show(LibraryPage.saved);
      await model.show(LibraryPage.inbox);

      offline = true;
      final inbox = model.show(LibraryPage.inbox);
      expect(model.inbox.value, isA<ViewData<List<MarketNotice>>>());
      await inbox;
      expect(model.inbox.value, isA<ViewData<List<MarketNotice>>>());
      expect(model.inboxStale.value, isTrue);
      expect(model.savedStale.value, isFalse);

      await model.show(LibraryPage.saved);
      expect(model.saved.value, isA<ViewData<List<String>>>());
      expect(model.savedStale.value, isTrue);

      offline = false;
      await model.show(LibraryPage.saved);
      expect(model.savedStale.value, isFalse);
      expect(model.inboxStale.value, isTrue);
      await model.show(LibraryPage.inbox);
      expect(model.inboxStale.value, isFalse);
    });

    test('with nothing loaded yet, a failure still shows the error', () async {
      final api = RecordingApiClient((_) => throw const FormatException());
      final model = make(
        library: LibraryRepositoryImpl(
          WatchlistRemoteDataSource(api),
          NoticesRemoteDataSource(api),
        ),
      );
      addTearDown(model.onClose);
      await model.show(LibraryPage.saved);
      await model.show(LibraryPage.inbox);

      expect(model.saved.value, isA<ViewFailure<List<String>>>());
      expect(model.inbox.value, isA<ViewFailure<List<MarketNotice>>>());
      expect(model.savedStale.value, isFalse);
      expect(model.inboxStale.value, isFalse);
    });
  });
}

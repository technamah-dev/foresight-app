import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/services/analytics_service.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/alert.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/price.dart';
import 'package:foresight/modules/market_alerts/market_alerts_view_model.dart';
import 'package:foresight/modules/pro/paywall_source.dart';

import '../../helpers/fake_dialog_service.dart';
import '../../helpers/fake_engagement_repositories.dart';
import '../../helpers/fake_market_repository.dart';
import '../../helpers/fake_navigation_service.dart';
import '../../helpers/fake_push_service.dart';
import '../../helpers/fake_session_service.dart';
import '../../helpers/recording_analytics_service.dart';
import '../alerts/alerts_view_model_test.dart' show sampleAlerts;
import '../market_detail/market_detail_view_model_test.dart'
    show detail, ticker;

/// The sample market's alerts and one on another market.
List<Alert> mixedAlerts() => <Alert>[
  ...sampleAlerts(),
  Alert(
    id: 'alr_other',
    ticker: 'SAMPLE-CPI-27JAN',
    type: AlertType.result,
    createdAt: DateTime.utc(2026, 12, 3),
  ),
];

void main() {
  late FakeAlertsRepository alerts;
  late FakeSessionService session;
  late FakePushService push;
  late FakeNavigationService navigation;
  late FakeDialogService dialog;
  late RecordingAnalyticsService analytics;
  late int registered;

  setUp(() {
    alerts = FakeAlertsRepository(mixedAlerts());
    session = FakeSessionService(isAuthenticated: true, isPro: true);
    push = FakePushService(permitted: true);
    navigation = FakeNavigationService();
    dialog = FakeDialogService();
    analytics = RecordingAnalyticsService();
    registered = 0;
  });

  tearDown(() => push.close());

  MarketAlertsViewModel make({String? market = ticker}) =>
      MarketAlertsViewModel(
        ticker: market,
        alerts: alerts,
        markets: FakeMarketRepository()
          ..onDetail = ((_) => Ok<MarketDetail>(detail())),
        session: session,
        push: push,
        registerDevice: () async => registered++,
        navigation: navigation,
        dialog: dialog,
        analytics: analytics,
      );

  Future<MarketAlertsViewModel> ready() async {
    final viewModel = make()..onReady();
    await pumpEventQueue();
    return viewModel;
  }

  List<String> creates() => <String>[
    for (final call in alerts.calls)
      if (call.startsWith('create')) call,
  ];

  test("only this market's alerts, on their switches", () async {
    final viewModel = await ready();

    expect(viewModel.title, detail().market.title);
    expect(viewModel.isOn(AlertType.priceMove), isTrue);
    expect(viewModel.isOn(AlertType.result), isFalse);
    expect(viewModel.isOn(AlertType.closingSoon), isFalse);
    expect(viewModel.customAlerts.map((alert) => alert.id), <String>['alr_2']);
    expect(viewModel.showNotificationsNote, isFalse);
    viewModel.onClose();
  });

  test('a route without a market: not found, nothing sent', () async {
    final viewModel = make(market: null)..onReady();
    await pumpEventQueue();
    await viewModel.setAlert(AlertType.result, on: true);
    viewModel.price.text = '40';
    await viewModel.addCustom();

    expect(
      viewModel.state.value,
      isA<ViewFailure<List<Alert>>>().having(
        (state) => state.failure,
        'failure',
        isA<NotFoundFailure>(),
      ),
    );
    expect(viewModel.title, '');
    expect(alerts.calls, isEmpty);
  });

  test('a failed read can be tried again', () async {
    alerts.listFailure = const NetworkFailure();
    final viewModel = await ready();
    expect(viewModel.state.value, isA<ViewFailure<List<Alert>>>());

    alerts.listFailure = null;
    await viewModel.load();

    expect(viewModel.isOn(AlertType.priceMove), isTrue);
  });

  test('on saves the alert and asks for notifications once', () async {
    push.permitted = false;
    final viewModel = await ready();
    expect(viewModel.showNotificationsNote, isTrue);

    final saving = viewModel.setAlert(AlertType.result, on: true);
    expect(viewModel.isOn(AlertType.result), isTrue);
    await viewModel.setAlert(AlertType.result, on: false);
    await saving;
    await viewModel.setAlert(AlertType.closingSoon, on: true);

    expect(creates(), <String>[
      'create $ticker result',
      'create $ticker closing_soon',
    ]);
    expect(analytics.events.first, isA<AlertCreated>());
    expect(analytics.events.first.parameters, <String, Object>{
      'ticker': ticker,
      'type': 'result',
    });
    expect(push.requests, 1);
    expect(viewModel.notificationsOn.value, isTrue);
    expect(viewModel.showNotificationsNote, isFalse);
    expect(registered, 1);
    expect(viewModel.saving, isEmpty);
  });

  test('refused: the alert is still saved and the note shows', () async {
    push
      ..permitted = false
      ..grantOnRequest = false;
    alerts.stored.clear();
    final viewModel = await ready();
    expect(viewModel.showNotificationsNote, isFalse);

    await viewModel.setAlert(AlertType.result, on: true);

    expect(viewModel.isOn(AlertType.result), isTrue);
    expect(viewModel.showNotificationsNote, isTrue);
    expect(dialog.messages, isEmpty);
    expect(registered, 0);
  });

  test('already allowed: nothing is asked', () async {
    final viewModel = await ready();

    await viewModel.setAlert(AlertType.result, on: true);

    expect(push.requests, 0);
    expect(viewModel.notificationsOn.value, isTrue);
  });

  test('off deletes the alert; no change sends nothing', () async {
    final viewModel = await ready();

    await viewModel.setAlert(AlertType.priceMove, on: true);
    await viewModel.setAlert(AlertType.result, on: false);
    await viewModel.setAlert(AlertType.priceMove, on: false);

    expect(alerts.calls.skip(1), <String>['delete alr_1']);
    expect(viewModel.isOn(AlertType.priceMove), isFalse);
    expect(analytics.events.single, isA<AlertDeleted>());
    expect(push.requests, 0);
  });

  test('a failure puts the switch back and says why', () async {
    alerts
      ..createFailure = const NetworkFailure()
      ..deleteFailure = const NetworkFailure();
    final viewModel = await ready();

    await viewModel.setAlert(AlertType.result, on: true);
    await viewModel.setAlert(AlertType.priceMove, on: false);

    expect(viewModel.isOn(AlertType.result), isFalse);
    expect(viewModel.isOn(AlertType.priceMove), isTrue);
    expect(dialog.messages, <String>[
      const NetworkFailure().messageKey,
      const NetworkFailure().messageKey,
    ]);
    expect(analytics.events, isEmpty);
    expect(push.requests, 0);
  });

  test('Pro: Add saves an alert at the price typed', () async {
    push.permitted = false;
    final viewModel = await ready();

    viewModel
      ..selectType(AlertType.priceBelow)
      ..selectType(null)
      ..selectType(AlertType.result)
      ..price.text = ' 40 ';
    await viewModel.addCustom();

    expect(creates(), <String>['create $ticker price_below']);
    expect(alerts.stored.last.threshold, Price(4000));
    expect(viewModel.customAlerts.map((alert) => alert.id), <String>[
      'alr_2',
      alerts.stored.last.id,
    ]);
    expect(viewModel.price.text, isEmpty);
    expect(viewModel.adding.value, isFalse);
    expect(dialog.messages, <String>['market_alerts.added']);
    expect(analytics.events.single.parameters['type'], 'price_below');
    expect(push.requests, 1);
  });

  test('a price that is not 1 to 99 is never sent', () async {
    final viewModel = await ready();

    for (final text in <String>['', '0', '100', '4.5', 'ab']) {
      viewModel.price.text = text;
      await viewModel.addCustom();
    }

    expect(creates(), isEmpty);
    expect(
      dialog.messages,
      List<String>.filled(5, 'market_alerts.price_invalid'),
    );
  });

  test('a failed add keeps the price and says why', () async {
    alerts.createFailure = const NetworkFailure();
    final viewModel = await ready();

    viewModel.price.text = '40';
    await viewModel.addCustom();

    expect(viewModel.price.text, '40');
    expect(viewModel.adding.value, isFalse);
    expect(dialog.messages, <String>[const NetworkFailure().messageKey]);
  });

  test('without Pro, Add opens Pro, read again on return', () async {
    session.isPro = false;
    final viewModel = await ready();
    expect(viewModel.pro.value, isFalse);

    session.isPro = true;
    await viewModel.addCustom();

    expect(navigation.calls.single.route, Routes.pro);
    expect(navigation.calls.single.arguments, PaywallSource.customAlert);
    expect(viewModel.pro.value, isTrue);
    expect(creates(), isEmpty);
  });

  test('Delete removes a custom alert; a second one waits', () async {
    final viewModel = await ready();
    final alert = viewModel.customAlerts.single;

    final first = viewModel.delete(alert);
    await viewModel.delete(alert);
    await first;

    expect(viewModel.customAlerts, isEmpty);
    expect(dialog.messages, <String>['alerts.deleted']);

    alerts.deleteFailure = const NetworkFailure();
    await viewModel.delete(sampleAlerts().first);
    expect(viewModel.isOn(AlertType.priceMove), isTrue);
    expect(dialog.messages.last, const NetworkFailure().messageKey);
  });

  test('the note asks, and says where to turn them on if refused', () async {
    push
      ..permitted = false
      ..grantOnRequest = false;
    final viewModel = await ready();

    await viewModel.turnOnNotifications();

    expect(push.requests, 1);
    expect(dialog.messages, <String>['alerts.notifications_refused']);
  });

  test('closed: late answers change nothing', () async {
    final viewModel = make()
      ..onReady()
      ..onClose();
    await pumpEventQueue();

    expect(viewModel.state.value, isA<ViewLoading<List<Alert>>>());
    await viewModel.setAlert(AlertType.result, on: true);
    await viewModel.addCustom();
    await viewModel.delete(sampleAlerts().last);
    await viewModel.turnOnNotifications();
    expect(dialog.messages, isEmpty);
    expect(analytics.events, isEmpty);
    expect(registered, 0);

    make()
      ..onClose()
      ..onReady();
    await pumpEventQueue();
    expect(alerts.calls.where((call) => call == 'alerts'), hasLength(1));
  });

  group('pull to refresh (Sprint 18)', () {
    test('a failure keeps the switches, marked stale', () async {
      final viewModel = await ready();
      addTearDown(viewModel.onClose);
      alerts.listFailure = const NetworkFailure();
      final refresh = viewModel.reload();
      expect(viewModel.state.value, isA<ViewData<List<Alert>>>());
      await refresh;

      expect(viewModel.isOn(AlertType.priceMove), isTrue);
      expect(viewModel.stale.value, isTrue);

      alerts.listFailure = null;
      await viewModel.reload();
      expect(viewModel.stale.value, isFalse);
    });

    test('with nothing on screen, a failure shows the error', () async {
      alerts.listFailure = const NetworkFailure();
      final viewModel = await ready();
      addTearDown(viewModel.onClose);
      await viewModel.reload();

      expect(viewModel.state.value, isA<ViewFailure<List<Alert>>>());
      expect(viewModel.stale.value, isFalse);
    });
  });
}

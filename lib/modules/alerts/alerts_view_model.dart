import 'dart:async';

import 'package:foresight/app/market_titles.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/core/services/analytics_service.dart';
import 'package:foresight/core/services/dialog_service.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/core/services/push_service.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/alert.dart';
import 'package:foresight/data/repositories/alerts_repository.dart';
import 'package:foresight/data/repositories/market_repository.dart';
import 'package:get/get.dart';

/// The user's alerts (Sprint 5 spec §4): each market's title and what it
/// watches, with Delete; a tap opens the market. While notifications are
/// off, a note says so and offers to turn them on.
class AlertsViewModel extends GetxController {
  AlertsViewModel({
    required this._alerts,
    required MarketRepository markets,
    required this._push,
    required this._registerDevice,
    required this._navigation,
    required this._dialog,
    required this._analytics,
  }) : titles = MarketTitles(markets);

  final AlertsRepository _alerts;
  final PushService _push;

  /// Sends the push token once notifications are allowed.
  final Future<void> Function() _registerDevice;
  final NavigationService _navigation;
  final DialogService _dialog;
  final AnalyticsService _analytics;

  /// The alerts' market titles.
  final MarketTitles titles;

  final Rx<ViewState<List<Alert>>> state = Rx<ViewState<List<Alert>>>(
    const ViewLoading<List<Alert>>(),
  );

  /// True until the permission is read, so the note never flashes.
  final RxBool notificationsOn = true.obs;

  /// The alerts being deleted; their Delete waits.
  final RxSet<String> deleting = <String>{}.obs;

  var _closed = false;
  var _generation = 0;

  @override
  void onReady() {
    super.onReady();
    if (_closed) return;
    unawaited(load());
    unawaited(_readPermission());
  }

  @override
  void onClose() {
    _closed = true;
    titles.close();
    super.onClose();
  }

  List<Alert> get _shown => switch (state.value) {
    ViewData(:final data) => data,
    _ => const <Alert>[],
  };

  Future<void> load() async {
    final generation = ++_generation;
    state.value = const ViewLoading<List<Alert>>();
    final result = await _alerts.alerts();
    if (_closed || generation != _generation) return;
    switch (result) {
      case Ok(:final value):
        _show(value);
        titles.load(value.map((alert) => alert.ticker));
      case Err(:final failure):
        state.value = ViewFailure<List<Alert>>(failure);
    }
  }

  void _show(List<Alert> alerts) => state.value = alerts.isEmpty
      ? const ViewEmpty<List<Alert>>()
      : ViewData<List<Alert>>(alerts);

  Future<void> _readPermission() async {
    final on = await _push.hasPermission();
    if (!_closed) notificationsOn.value = on;
  }

  Future<void> turnOnNotifications() async {
    final on = await _push.requestPermission();
    if (_closed) return;
    notificationsOn.value = on;
    if (on) {
      unawaited(_registerDevice());
    } else {
      _dialog.showMessage('alerts.notifications_refused');
    }
  }

  Future<void> delete(Alert alert) async {
    if (!deleting.add(alert.id)) return;
    final result = await _alerts.delete(alert.id);
    if (_closed) return;
    deleting.remove(alert.id);
    switch (result) {
      case Ok():
        _analytics.track(AlertDeleted(type: alert.type.wire));
        _show(<Alert>[
          for (final shown in _shown)
            if (shown.id != alert.id) shown,
        ]);
        _dialog.showMessage('alerts.deleted');
      case Err(:final failure):
        _dialog.showMessage(failure.messageKey);
    }
  }

  void openMarket(Alert alert) =>
      unawaited(_navigation.toNamed(Routes.marketDetailOf(alert.ticker)));

  void browseMarkets() => unawaited(_navigation.offAllNamed(Routes.markets));
}

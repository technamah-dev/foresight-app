import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:foresight/app/market_titles.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/services/analytics_service.dart';
import 'package:foresight/core/services/dialog_service.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/core/services/push_service.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/alert.dart';
import 'package:foresight/data/models/price.dart';
import 'package:foresight/data/repositories/alerts_repository.dart';
import 'package:foresight/data/repositories/market_repository.dart';
import 'package:foresight/modules/pro/paywall_source.dart';
import 'package:get/get.dart';

/// One market's alerts (Sprint 5 spec §4): switches for the standard alerts
/// and, with Pro, alerts at a price the user picks. The first alert saved
/// asks for the notification permission; refused, alerts are still saved.
class MarketAlertsViewModel extends GetxController {
  MarketAlertsViewModel({
    required this.ticker,
    required this._alerts,
    required MarketRepository markets,
    required this._session,
    required this._push,
    required this._registerDevice,
    required this._navigation,
    required this._dialog,
    required this._analytics,
  }) : titles = MarketTitles(markets);

  /// The route's market ticker; null when the route had none.
  final String? ticker;
  final AlertsRepository _alerts;
  final SessionService _session;
  final PushService _push;

  /// Sends the push token once notifications are allowed.
  final Future<void> Function() _registerDevice;
  final NavigationService _navigation;
  final DialogService _dialog;
  final AnalyticsService _analytics;

  final MarketTitles titles;

  /// This market's alerts.
  final Rx<ViewState<List<Alert>>> state = Rx<ViewState<List<Alert>>>(
    const ViewLoading<List<Alert>>(),
  );

  /// The switches being saved, showing the new value until the answer.
  final RxMap<AlertType, bool> saving = <AlertType, bool>{}.obs;

  /// The custom alerts being deleted.
  final RxSet<String> deleting = <String>{}.obs;

  /// True until the permission is read, so the note never flashes.
  final RxBool notificationsOn = true.obs;

  /// Whether the user has Pro; read again after the paywall.
  late final RxBool pro = _session.isPro.obs;

  /// The kind of custom alert to add.
  final Rx<AlertType> customType = AlertType.priceAbove.obs;

  /// The custom alert's price, a whole number from 1 to 99.
  final TextEditingController price = TextEditingController();
  final RxBool adding = false.obs;

  var _closed = false;
  var _generation = 0;
  var _asked = false;

  String get title => titles.of(ticker ?? '');

  List<Alert> get _shown => switch (state.value) {
    ViewData(:final data) => data,
    _ => const <Alert>[],
  };

  /// Whether a standard alert is on, or is being turned on.
  bool isOn(AlertType type) =>
      saving[type] ?? _shown.any((alert) => alert.type == type);

  List<Alert> get customAlerts => <Alert>[
    for (final alert in _shown)
      if (alert.type.isCustom) alert,
  ];

  /// The note shows once the market has an alert that cannot reach the user.
  bool get showNotificationsNote => !notificationsOn.value && _shown.isNotEmpty;

  @override
  void onReady() {
    super.onReady();
    if (_closed) return;
    if (ticker case final ticker?) titles.load(<String>[ticker]);
    unawaited(load());
    unawaited(_readPermission());
  }

  @override
  void onClose() {
    _closed = true;
    titles.close();
    price.dispose();
    super.onClose();
  }

  /// A refresh failed: the switches and custom alerts may be out of date.
  final RxBool stale = false.obs;

  /// This market's alerts, replacing the screen. Retry calls it again.
  Future<void> load() => _load(keep: false);

  /// Pull to refresh: a failure keeps the alerts on screen and marks them
  /// stale (Sprint 18 spec T2, T3).
  Future<void> reload() => _load(keep: true);

  Future<void> _load({required bool keep}) async {
    final ticker = this.ticker;
    if (ticker == null) {
      state.value = const ViewFailure<List<Alert>>(NotFoundFailure());
      return;
    }
    final generation = ++_generation;
    final keeping = keep && state.value is ViewData<List<Alert>>;
    if (!keeping) state.value = const ViewLoading<List<Alert>>();
    final result = await _alerts.alerts();
    if (_closed || generation != _generation) return;
    switch (result) {
      case Ok(:final value):
        stale.value = false;
        state.value = ViewData<List<Alert>>(<Alert>[
          for (final alert in value)
            if (alert.ticker == ticker) alert,
        ]);
      case Err(:final failure):
        stale.value = keeping;
        if (!keeping) state.value = ViewFailure<List<Alert>>(failure);
    }
  }

  Future<void> _readPermission() async {
    final on = await _push.hasPermission();
    if (!_closed) notificationsOn.value = on;
  }

  /// A standard switch: on sends `POST /alerts`, off `DELETE`. A failure
  /// puts the switch back and says why.
  Future<void> setAlert(AlertType type, {required bool on}) async {
    final ticker = this.ticker;
    if (ticker == null || saving.containsKey(type) || isOn(type) == on) {
      return;
    }
    saving[type] = on;
    final Result<Object?> result;
    if (on) {
      result = await _alerts.create(NewAlert(ticker: ticker, type: type));
      if (_closed) return;
      if (result case Ok(:final Alert value)) _add(value);
    } else {
      result = await _remove(_shown.firstWhere((alert) => alert.type == type));
      if (_closed) return;
    }
    saving.remove(type);
    switch (result) {
      case Ok() when on:
        await _askOnce();
      case Ok():
        break;
      case Err(:final failure):
        _dialog.showMessage(failure.messageKey);
    }
  }

  void selectType(AlertType? type) {
    if (type != null && type.isCustom) customType.value = type;
  }

  /// Adds a custom alert at the price typed. Without Pro, opens Pro.
  Future<void> addCustom() async {
    final ticker = this.ticker;
    if (_closed || ticker == null || adding.value) return;
    if (!pro.value) {
      await openPro();
      return;
    }
    final threshold = _threshold(price.text);
    if (threshold == null) {
      _dialog.showMessage('market_alerts.price_invalid');
      return;
    }
    adding.value = true;
    final result = await _alerts.create(
      NewAlert(ticker: ticker, type: customType.value, threshold: threshold),
    );
    if (_closed) return;
    adding.value = false;
    switch (result) {
      case Ok(:final value):
        price.clear();
        _add(value);
        _dialog.showMessage('market_alerts.added');
        await _askOnce();
      case Err(:final failure):
        _dialog.showMessage(failure.messageKey);
    }
  }

  /// A whole percent from 1 to 99 as a price; anything else is null.
  static Price? _threshold(String text) {
    final percent = int.tryParse(text.trim());
    if (percent == null || percent < 1 || percent > 99) return null;
    return Price(percent * 100);
  }

  Future<void> delete(Alert alert) async {
    if (!deleting.add(alert.id)) return;
    final result = await _remove(alert);
    if (_closed) return;
    deleting.remove(alert.id);
    _dialog.showMessage(switch (result) {
      Ok() => 'alerts.deleted',
      Err(:final failure) => failure.messageKey,
    });
  }

  void _add(Alert alert) {
    _analytics.track(AlertCreated(ticker: alert.ticker, type: alert.type.wire));
    state.value = ViewData<List<Alert>>(<Alert>[..._shown, alert]);
  }

  Future<Result<void>> _remove(Alert alert) async {
    final result = await _alerts.delete(alert.id);
    if (result is Ok<void> && !_closed) {
      _analytics.track(AlertDeleted(type: alert.type.wire));
      state.value = ViewData<List<Alert>>(<Alert>[
        for (final shown in _shown)
          if (shown.id != alert.id) shown,
      ]);
    }
    return result;
  }

  /// After the first alert saved here, asks for notifications unless they
  /// are already allowed.
  Future<void> _askOnce() async {
    if (_asked) return;
    _asked = true;
    if (await _push.hasPermission()) {
      if (!_closed) notificationsOn.value = true;
      return;
    }
    await _request(sayIfRefused: false);
  }

  /// From the note: asks, and says where to turn them on if refused.
  Future<void> turnOnNotifications() => _request(sayIfRefused: true);

  Future<void> _request({required bool sayIfRefused}) async {
    final on = await _push.requestPermission();
    if (_closed) return;
    notificationsOn.value = on;
    if (on) {
      unawaited(_registerDevice());
    } else if (sayIfRefused) {
      _dialog.showMessage('alerts.notifications_refused');
    }
  }

  /// Pro, from the custom alerts; Pro is read again on return.
  Future<void> openPro() async {
    await _navigation.toNamed(Routes.pro, arguments: PaywallSource.customAlert);
    if (!_closed) pro.value = _session.isPro;
  }
}

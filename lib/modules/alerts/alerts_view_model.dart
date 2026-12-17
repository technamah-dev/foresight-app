import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:foresight/app/market_titles.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/core/services/analytics_service.dart';
import 'package:foresight/core/services/dialog_service.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/core/services/push_service.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/alert.dart';
import 'package:foresight/data/models/market_notice.dart';
import 'package:foresight/data/repositories/alerts_repository.dart';
import 'package:foresight/data/repositories/library_repository.dart';
import 'package:foresight/data/repositories/market_repository.dart';
import 'package:foresight/modules/library/library_page.dart';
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
    this._library,
    LibraryPage initial = LibraryPage.rules,
  }) : page = initial.obs,
       titles = MarketTitles(markets);

  final AlertsRepository _alerts;
  final LibraryRepository? _library;
  final Rx<LibraryPage> page;
  final TextEditingController search = TextEditingController();
  final RxString query = ''.obs;
  final Rx<WatchlistOrder> order = WatchlistOrder.newest.obs;

  void clearSearch() {
    search.clear();
    query.value = '';
  }

  // The repository returns newest first. Sort only a copy so a change of
  // order never affects removal, refresh or the original save sequence.
  List<String> visibleMarkets(List<String> savedTickers) {
    final term = query.value.trim().toLowerCase();
    final matches = savedTickers
        .where(
          (ticker) =>
              term.isEmpty ||
              ticker.toLowerCase().contains(term) ||
              titles.of(ticker).toLowerCase().contains(term),
        )
        .toList();
    switch (order.value) {
      case WatchlistOrder.newest:
        return matches;
      case WatchlistOrder.oldest:
        return matches.reversed.toList();
      case WatchlistOrder.title:
        final names = {for (final t in matches) t: titles.of(t).toLowerCase()};
        return matches..sort((a, b) {
          final byTitle = names[a]!.compareTo(names[b]!);
          return byTitle == 0 ? a.compareTo(b) : byTitle;
        });
    }
  }

  final Rx<ViewState<List<String>>> saved = Rx<ViewState<List<String>>>(
    const ViewLoading<List<String>>(),
  );
  final Rx<ViewState<List<MarketNotice>>> inbox =
      Rx<ViewState<List<MarketNotice>>>(
        const ViewLoading<List<MarketNotice>>(),
      );
  final RxSet<String> pending = <String>{}.obs;

  /// A refresh of the watchlist or the inbox failed; what shows may be old.
  final RxBool savedStale = false.obs;
  final RxBool inboxStale = false.obs;
  final RxBool unreadOnly = false.obs;
  final RxBool pushPaused = false.obs;
  final RxBool updatingInbox = false.obs;

  Future<void> updateInbox({bool? paused}) async {
    final repo = _library;
    final current = inbox.value;
    if (repo == null ||
        updatingInbox.value ||
        _closed ||
        pending.isNotEmpty ||
        page.value != LibraryPage.inbox ||
        current is! ViewData<List<MarketNotice>>) {
      return;
    }
    final items = current.data;
    final ids = [
      for (final n in items)
        if (!n.read) n.event.id,
    ];
    if (paused == null && ids.isEmpty) return;
    updatingInbox.value = true;
    final generation = _generation;
    try {
      final result = paused == null
          ? await repo.markBatch(ids)
          : await repo.setPushPaused(paused: paused);
      if (_closed || generation != _generation) return;
      switch (result) {
        case Ok():
          if (paused != null) {
            pushPaused.value = paused;
          } else {
            inbox.value = ViewData([for (final n in items) n.asRead()]);
          }
        case Err(:final failure):
          _dialog.showMessage(failure.messageKey);
      }
    } finally {
      if (!_closed) updatingInbox.value = false;
    }
  }

  bool get hasLibrary => _library != null;
  Future<void> show(LibraryPage next) async {
    if (updatingInbox.value) return;
    page.value = next;
    final repo = _library;
    if (next == LibraryPage.rules || repo == null) {
      await load();
      return;
    }
    final generation = ++_generation;
    // A list already on screen stays while it reloads, and stays marked
    // stale if the reload fails (Sprint 18 spec T2).
    if (next == LibraryPage.saved) {
      final keeping = saved.value is ViewData<List<String>>;
      if (!keeping) saved.value = const ViewLoading<List<String>>();
      final result = await repo.saved();
      if (_closed || generation != _generation) return;
      switch (result) {
        case Ok(:final value):
          savedStale.value = false;
          saved.value = value.isEmpty
              ? const ViewEmpty<List<String>>()
              : ViewData(value);
          titles.load(value);
        case Err(:final failure):
          savedStale.value = keeping;
          if (!keeping) saved.value = ViewFailure(failure);
      }
    } else {
      final keeping = inbox.value is ViewData<List<MarketNotice>>;
      if (!keeping) inbox.value = const ViewLoading<List<MarketNotice>>();
      final result = await repo.notices();
      if (_closed || generation != _generation) return;
      switch (result) {
        case Ok(:final value):
          inboxStale.value = false;
          pushPaused.value = value.pushPaused;
          inbox.value = ViewData(value.items);
          titles.load(value.items.map((n) => n.event.ticker));
        case Err(:final failure):
          inboxStale.value = keeping;
          if (!keeping) inbox.value = ViewFailure(failure);
      }
    }
  }

  Future<void> removeSaved(String ticker) async {
    final repo = _library;
    if (repo == null || !pending.add(ticker)) return;
    final result = await repo.setSaved(ticker, saved: false);
    if (_closed) return;
    pending.remove(ticker);
    switch (result) {
      case Ok():
        if (saved.value case ViewData(:final data)) {
          final remaining = data.where((t) => t != ticker).toList();
          saved.value = remaining.isEmpty
              ? const ViewEmpty<List<String>>()
              : ViewData(remaining);
        }
      case Err(:final failure):
        _dialog.showMessage(failure.messageKey);
    }
  }

  Future<void> visit(String ticker, {MarketNotice? notice}) async {
    if (_closed || updatingInbox.value || !pending.add(ticker)) return;
    final repo = _library;
    final generation = _generation;
    if (notice != null && !notice.read && repo != null) {
      final result = await repo.markRead(notice.event.id);
      if (_closed) return;
      if (generation != _generation) {
        pending.remove(ticker);
        return;
      }
      if (result case Err(:final failure)) {
        _dialog.showMessage(failure.messageKey);
      } else if (inbox.value case ViewData(:final data)) {
        inbox.value = ViewData([
          for (final item in data)
            if (item.event.id == notice.event.id) item.asRead() else item,
        ]);
      }
    }
    pending.remove(ticker);
    if (_closed) return;
    await _navigation.toNamed(Routes.marketDetailOf(ticker));
    if (!_closed && page.value == LibraryPage.saved) {
      await show(LibraryPage.saved);
    }
  }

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
    unawaited(show(page.value));
    unawaited(_readPermission());
  }

  @override
  void onClose() {
    _closed = true;
    search.dispose();
    titles.close();
    super.onClose();
  }

  List<Alert> get _shown => switch (state.value) {
    ViewData(:final data) => data,
    _ => const <Alert>[],
  };

  /// A refresh of the alert rules failed; the rules shown may be old.
  final RxBool stale = false.obs;

  /// The alert rules. Rules already on screen stay while they reload, and
  /// stay marked stale if the reload fails.
  Future<void> load() async {
    final generation = ++_generation;
    final keeping = state.value is ViewData<List<Alert>>;
    if (!keeping) state.value = const ViewLoading<List<Alert>>();
    final result = await _alerts.alerts();
    if (_closed || generation != _generation) return;
    switch (result) {
      case Ok(:final value):
        stale.value = false;
        _show(value);
        titles.load(value.map((alert) => alert.ticker));
      case Err(:final failure):
        stale.value = keeping;
        if (!keeping) state.value = ViewFailure<List<Alert>>(failure);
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

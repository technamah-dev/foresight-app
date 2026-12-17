import 'dart:async';

import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/app/widgets/app_navigation_bar.dart';
import 'package:foresight/core/services/analytics_service.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/market_query.dart';
import 'package:foresight/data/models/market_tick.dart';
import 'package:foresight/data/realtime/live_prices.dart';
import 'package:foresight/data/realtime/realtime_service.dart';
import 'package:foresight/data/repositories/config_repository.dart';
import 'package:foresight/data/repositories/market_repository.dart';
import 'package:foresight/domain/discover.dart';
import 'package:foresight/modules/library/library_page.dart';
import 'package:get/get.dart';

/// Home: the featured market and the trending list, kept live.
class HomeViewModel extends GetxController {
  HomeViewModel({
    required this._markets,
    required this._config,
    required this._session,
    required this._realtime,
    required this._navigation,
    required this._analytics,
    this._pollInterval = LivePrices.defaultPollInterval,
  });

  final MarketRepository _markets;
  final ConfigRepository _config;
  final SessionService _session;
  final RealtimeService _realtime;
  final NavigationService _navigation;
  final AnalyticsService _analytics;
  final Duration _pollInterval;

  late final LivePrices _live = LivePrices(
    realtime: _realtime,
    onTick: _applyTick,
    onPoll: _poll,
    pollInterval: _pollInterval,
  );

  final Rx<ViewState<Discover>> state = Rx<ViewState<Discover>>(
    const ViewLoading<Discover>(),
  );

  /// A refresh failed: what is on screen may be out of date.
  final RxBool stale = false.obs;

  /// The data attribution from `GET /config`, if it sends one.
  final RxnString attribution = RxnString();

  /// Loads are numbered so a late answer never overwrites a newer one.
  int _generation = 0;

  bool get showProBanner => !_session.isPro;

  @override
  void onReady() {
    super.onReady();
    unawaited(load());
    unawaited(_loadAttribution());
  }

  /// Loads the first page of open markets and ranks it for Home; [refresh]
  /// skips the cache. A failure keeps what is on screen and marks it stale;
  /// with nothing on screen, it shows the error.
  Future<void> load({bool refresh = false}) =>
      _load(refresh: refresh, silent: false);

  Future<void> _load({required bool refresh, required bool silent}) async {
    final generation = ++_generation;
    final shown = state.value;
    if (!silent && shown is! ViewData<Discover>) {
      state.value = const ViewLoading<Discover>();
    }
    final result = await _markets.list(MarketQuery(), refresh: refresh);
    if (generation != _generation) return;
    switch (result) {
      case Ok(:final value):
        final discover = Discover.from(value.markets);
        stale.value = false;
        state.value = discover.isEmpty
            ? const ViewEmpty<Discover>()
            : ViewData<Discover>(discover);
        _live.watch(discover.tickers);
      case Err(:final failure):
        if (shown is ViewData<Discover>) {
          stale.value = true;
        } else if (!silent) {
          state.value = ViewFailure<Discover>(failure);
        }
    }
  }

  /// While the socket is not live: refresh quietly, only once something
  /// has loaded.
  Future<void> _poll() async {
    if (state.value case ViewData<Discover>() || ViewEmpty<Discover>()) {
      await _load(refresh: true, silent: true);
    }
  }

  void _applyTick(MarketTick tick) {
    if (state.value case ViewData<Discover>(data: final discover)) {
      state.value = ViewData<Discover>(discover.applyTick(tick));
    }
  }

  Future<void> _loadAttribution() async {
    if (await _config.load() case Ok(:final value)) {
      attribution.value = value.attributionText;
    }
  }

  void openMarket(MarketSummary market) =>
      unawaited(_navigation.toNamed(Routes.marketDetailOf(market.ticker)));

  /// Opens Markets filtered by [category]; null is All.
  void openCategory(MarketCategory? category) {
    _analytics.track(MarketsFiltered(category: category?.apiValue ?? 'all'));
    unawaited(_navigation.offAllNamed(Routes.markets, arguments: category));
  }

  void openLibrary(LibraryPage page) =>
      unawaited(_navigation.toNamed(Routes.alerts, arguments: page));

  void openPro() => unawaited(_navigation.toNamed(Routes.pro));

  void selectTab(AppTab tab) => unawaited(_navigation.offAllNamed(tab.route));

  /// Another page covers this screen: live prices pause, so the socket
  /// carries nothing for it (Sprint 19 spec U3).
  void pauseUpdates() => _live.pause();

  /// The screen shows again: live prices resume and refresh once.
  void resumeUpdates() => _live.resume();

  @override
  void onClose() {
    _generation++;
    _live.dispose();
    super.onClose();
  }
}

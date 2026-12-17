import 'dart:async';

import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/services/analytics_service.dart';
import 'package:foresight/core/services/dialog_service.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/candle.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/market_tick.dart';
import 'package:foresight/data/realtime/live_prices.dart';
import 'package:foresight/data/realtime/realtime_service.dart';
import 'package:foresight/data/repositories/config_repository.dart';
import 'package:foresight/data/repositories/library_repository.dart';
import 'package:foresight/data/repositories/market_repository.dart';
import 'package:foresight/domain/real_money_gate.dart';
import 'package:foresight/modules/pro/paywall_source.dart';
import 'package:get/get.dart';

/// One market: its prices kept live, its chart by range, its rules.
class MarketDetailViewModel extends GetxController {
  /// `ticker` is null when the route's ticker is not a market ticker: the
  /// screen then says the market was not found, and sends no request.
  MarketDetailViewModel({
    required this._ticker,
    required this._markets,
    required this._config,
    required this._session,
    required this._realtime,
    required this._navigation,
    required this._analytics,
    required this._gate,
    this._library,
    this._dialog,
    this._pollInterval = LivePrices.defaultPollInterval,
  });

  /// The range the chart opens on.
  static const CandleRange defaultRange = CandleRange.week;

  final String? _ticker;
  final LibraryRepository? _library;
  final DialogService? _dialog;
  final RxBool saving = false.obs;
  final RxnBool saved = RxnBool();
  bool get supportsSaving => _library != null && hasMarket;

  Future<void> _loadSaved() async {
    final library = _library;
    if (library == null) return;
    final result = await library.saved();
    if (_closed) return;
    if (result case Ok(:final value)) {
      saved.value = value.contains(_ticker);
    }
  }

  Future<void> toggleSaved() async {
    final library = _library;
    final ticker = _ticker;
    if (library == null || ticker == null || saving.value || _closed) return;
    saving.value = true;
    try {
      if (saved.value == null) {
        await _loadSaved();
        if (_closed) return;
        if (saved.value == null) {
          _dialog?.showMessage('library.unavailable');
          return;
        }
      }
      final target = saved.value != true;
      final result = await library.setSaved(ticker, saved: target);
      if (_closed) return;
      switch (result) {
        case Ok():
          saved.value = target;
        case Err(:final failure):
          _dialog?.showMessage(failure.messageKey);
      }
    } finally {
      if (!_closed) saving.value = false;
    }
  }

  final MarketRepository _markets;
  final ConfigRepository _config;
  final SessionService _session;
  final RealtimeService _realtime;
  final NavigationService _navigation;
  final AnalyticsService _analytics;
  final RealMoneyGate _gate;
  final Duration _pollInterval;

  late final LivePrices _live = LivePrices(
    realtime: _realtime,
    onTick: _applyTick,
    onPoll: _poll,
    pollInterval: _pollInterval,
  );

  final Rx<ViewState<MarketDetail>> state = Rx<ViewState<MarketDetail>>(
    const ViewLoading<MarketDetail>(),
  );
  final Rx<CandleRange> range = defaultRange.obs;
  final Rx<ViewState<CandleSeries>> chart = Rx<ViewState<CandleSeries>>(
    const ViewLoading<CandleSeries>(),
  );

  /// A refresh failed: what is on screen may be out of date.
  final RxBool stale = false.obs;
  final RxnString attribution = RxnString();

  /// Whether the user has Pro, read again when the brief or the paywall
  /// closes: a purchase on the paywall turns it on.
  late final RxBool pro = _session.isPro.obs;

  bool _viewed = false;
  bool _closed = false;
  int _generation = 0;
  int _chartGeneration = 0;

  @override
  void onReady() {
    super.onReady();
    if (_ticker == null) {
      state.value = const ViewFailure<MarketDetail>(NotFoundFailure());
      chart.value = const ViewFailure<CandleSeries>(NotFoundFailure());
      return;
    }
    unawaited(load());
    unawaited(_loadChart());
    unawaited(_loadAttribution());
    if (!saving.value && saved.value == null) {
      saving.value = true;
      unawaited(
        _loadSaved().whenComplete(() {
          if (!_closed) saving.value = false;
        }),
      );
    }
  }

  /// The market; [refresh] skips the cache. A failure keeps what is on
  /// screen and marks it stale; with nothing on screen, it shows the error.
  Future<void> load({bool refresh = false}) =>
      _load(refresh: refresh, silent: false);

  Future<void> _load({required bool refresh, required bool silent}) async {
    final ticker = _ticker;
    if (ticker == null) return;
    final generation = ++_generation;
    final shown = state.value;
    if (!silent && shown is! ViewData<MarketDetail>) {
      state.value = const ViewLoading<MarketDetail>();
    }
    final result = await _markets.detail(ticker, refresh: refresh);
    if (generation != _generation) return;
    switch (result) {
      case Ok(:final value):
        stale.value = false;
        state.value = ViewData<MarketDetail>(value);
        if (!_viewed) {
          _viewed = true;
          _analytics.track(MarketViewed(ticker: ticker));
        }
        _live.watch(<String>[ticker]);
      case Err(:final failure):
        if (shown is ViewData<MarketDetail>) {
          stale.value = true;
        } else if (!silent) {
          state.value = ViewFailure<MarketDetail>(failure);
        }
    }
  }

  /// Pull to refresh: the market and the chart, past the cache.
  Future<void> refreshAll() async {
    await Future.wait(<Future<void>>[
      load(refresh: true),
      _loadChart(refresh: true),
    ]);
  }

  Future<void> _poll() async {
    if (state.value is ViewData<MarketDetail>) {
      await _load(refresh: true, silent: true);
    }
  }

  void _applyTick(MarketTick tick) {
    if (state.value case ViewData<MarketDetail>(data: final detail)) {
      state.value = ViewData<MarketDetail>(detail.applyTick(tick));
    }
  }

  void selectRange(CandleRange value) {
    if (value == range.value) return;
    range.value = value;
    _analytics.track(ChartRangeSelected(range: value.apiValue));
    unawaited(_loadChart());
  }

  Future<void> retryChart() => _loadChart();

  /// The chart for the selected range. An answer for a range the user has
  /// already left is dropped.
  Future<void> _loadChart({bool refresh = false}) async {
    final ticker = _ticker;
    if (ticker == null) return;
    final generation = ++_chartGeneration;
    chart.value = const ViewLoading<CandleSeries>();
    final result = await _markets.candles(
      ticker,
      range.value,
      refresh: refresh,
    );
    if (generation != _chartGeneration) return;
    chart.value = switch (result) {
      Ok(:final value) => ViewData<CandleSeries>(value),
      Err(:final failure) => ViewFailure<CandleSeries>(failure),
    };
  }

  Future<void> _loadAttribution() async {
    if (await _config.load() case Ok(:final value)) {
      attribution.value = value.attributionText;
    }
  }

  /// Opens the trade sheet for [side]; only while the market is open.
  void buy(MarketSide side) {
    final ticker = _ticker;
    if (ticker == null) return;
    if (state.value case ViewData<MarketDetail>(:final data)
        when data.market.isOpen) {
      unawaited(
        _navigation.toNamed(Routes.tradeSheetOf(ticker), arguments: side),
      );
    }
  }

  /// Phase 2: "Trade with real money" shows only while real money is open.
  bool get showsRealMoney => _gate.isOpen;

  /// The real-money order for this market; only while the market is open.
  void tradeWithRealMoney() {
    final ticker = _ticker;
    if (ticker == null || !_gate.isOpen) return;
    if (state.value case ViewData<MarketDetail>(:final data)
        when data.market.isOpen) {
      unawaited(_navigation.toNamed(Routes.realMoneyOrderOf(ticker)));
    }
  }

  /// The AI brief for Pro users; Pro for everyone else.
  Future<void> openBrief() async {
    final ticker = _ticker;
    if (ticker == null) return;
    await (_session.isPro
        ? _navigation.toNamed(Routes.aiBriefOf(ticker))
        : _navigation.toNamed(
            Routes.pro,
            arguments: PaywallSource.briefTeaser,
          ));
    if (!_closed) pro.value = _session.isPro;
  }

  /// Whether the route named a market, so its alerts can open.
  bool get hasMarket => _ticker != null;

  /// The alerts for this market.
  void openAlerts() {
    final ticker = _ticker;
    if (ticker == null) return;
    unawaited(_navigation.toNamed(Routes.marketAlertsOf(ticker)));
  }

  /// Back to Markets when it is open below, else Markets alone.
  void openMarkets() {
    if (!_navigation.backTo(Routes.markets)) {
      unawaited(_navigation.offAllNamed(Routes.markets));
    }
  }

  /// Another page covers this screen: live prices pause, so the socket
  /// carries nothing for it (Sprint 19 spec U3).
  void pauseUpdates() => _live.pause();

  /// The screen shows again: live prices resume and refresh once.
  void resumeUpdates() => _live.resume();

  @override
  void onClose() {
    _closed = true;
    _generation++;
    _chartGeneration++;
    _live.dispose();
    super.onClose();
  }
}

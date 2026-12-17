import 'dart:async';

import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/app/widgets/points_text.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/services/analytics_service.dart';
import 'package:foresight/core/services/dialog_service.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/core/utils/foreground_timer.dart';
import 'package:foresight/core/utils/idempotency.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/points.dart';
import 'package:foresight/data/models/practice.dart';
import 'package:foresight/data/repositories/market_repository.dart';
import 'package:foresight/data/repositories/trading_repository.dart';
import 'package:get/get.dart';

/// A practice position (Sprint 4 spec §4): what it holds and is worth now,
/// with Sell early and Buy more. It refreshes on open, on pull and every
/// 15 s while open; a settled position gives way to the payout screen. The
/// server decides every number: the page only shows them.
class PositionViewModel extends GetxController {
  /// `ticker` is null when the route's ticker is not a market ticker: the
  /// page then says the market was not found, and sends nothing.
  PositionViewModel({
    required this._ticker,
    required this._trading,
    required this._markets,
    required this._navigation,
    required this._dialog,
    required this._analytics,
    this._keys = const IdempotencyKeys(),
    this._refreshInterval = defaultRefreshInterval,
  });

  /// How often an open position is read again while the page is open.
  static const Duration defaultRefreshInterval = Duration(seconds: 15);

  final String? _ticker;
  final TradingRepository _trading;
  final MarketRepository _markets;
  final NavigationService _navigation;
  final DialogService _dialog;
  final AnalyticsService _analytics;
  final IdempotencyKeys _keys;
  final Duration _refreshInterval;

  /// The position; [ViewEmpty] when the user holds none in this market.
  final Rx<ViewState<PracticePosition>> state = Rx<ViewState<PracticePosition>>(
    const ViewLoading<PracticePosition>(),
  );

  /// The market's title, once read; the page shows the ticker until then.
  final RxnString title = RxnString();

  /// A refresh failed: the position on screen may be out of date.
  final RxBool stale = false.obs;

  final RxBool selling = false.obs;

  /// The last Sell early failed; shown until the next try.
  final Rxn<AppFailure> sellError = Rxn<AppFailure>();

  /// The sale, once the server confirms it: the page then shows its result.
  final Rxn<ClosedPosition> sold = Rxn<ClosedPosition>();

  /// The sale intent's key: reused after a failure that may not have reached
  /// the server, new after a success, a definite refusal or Buy more.
  String? _sellKey;

  ForegroundTimer? _timer;
  bool _paused = false;
  int _generation = 0;
  bool _closed = false;

  /// Leaving for the payout screen: nothing more to load.
  bool _leaving = false;

  PracticePosition? get _openPosition => switch (state.value) {
    ViewData<PracticePosition>(:final data) when data.isOpen => data,
    _ => null,
  };

  @override
  void onReady() {
    super.onReady();
    // GetX runs onReady after a frame; the page may be gone by then.
    if (_closed) return;
    final ticker = _ticker;
    if (ticker == null) {
      state.value = const ViewFailure<PracticePosition>(NotFoundFailure());
      return;
    }
    unawaited(load());
    unawaited(_loadTitle(ticker));
    _timer = ForegroundTimer(_refreshInterval, _tick);
    if (_paused) _timer?.pause();
  }

  /// The position. A failure with nothing on screen shows the error; Retry
  /// calls this again.
  Future<void> load() => _load(silent: false);

  /// Pull to refresh: a failure keeps the position and marks it stale.
  Future<void> reload() => _load(silent: true);

  void _tick() {
    if (_openPosition != null && !selling.value) unawaited(reload());
  }

  Future<void> _load({required bool silent}) async {
    final ticker = _ticker;
    if (ticker == null || _leaving || sold.value != null) return;
    final generation = ++_generation;
    final shown = state.value;
    if (!silent && shown is! ViewData<PracticePosition>) {
      state.value = const ViewLoading<PracticePosition>();
    }
    final result = await _trading.position(ticker);
    if (_closed || generation != _generation) return;
    switch (result) {
      case Ok(value: final position?) when position.isSettled:
        _leaving = true;
        _timer?.cancel();
        unawaited(_navigation.offNamed(Routes.payoutOf(ticker)));
      case Ok(value: final position?):
        stale.value = false;
        state.value = ViewData<PracticePosition>(position);
      case Ok():
        stale.value = false;
        state.value = const ViewEmpty<PracticePosition>();
      case Err(:final failure):
        if (shown is ViewData<PracticePosition>) {
          stale.value = true;
        } else if (!silent) {
          state.value = ViewFailure<PracticePosition>(failure);
        }
    }
  }

  Future<void> _loadTitle(String ticker) async {
    final result = await _markets.detail(ticker);
    if (_closed) return;
    if (result case Ok(:final value)) title.value = value.market.title;
  }

  /// Asks first, with the position's value as the server last gave it; then
  /// sells the whole position (S4-4) and shows the realized P/L.
  Future<void> sellEarly() async {
    final ticker = _ticker;
    final position = _openPosition;
    if (ticker == null || position == null || selling.value) return;
    final value = position.marketValue ?? Points.zero;
    final confirmed = await _dialog.confirm(
      titleKey: 'position.sell_title',
      messageKey: 'position.sell_message',
      confirmKey: 'position.sell_confirm',
      messageParams: <String, String>{'value': PointsText.amount(value)},
    );
    if (!confirmed || _closed) return;
    final key = _sellKey ??= _keys.next();
    selling.value = true;
    sellError.value = null;
    final result = await _trading.closePosition(ticker, idempotencyKey: key);
    if (_closed) return;
    selling.value = false;
    switch (result) {
      case Ok(:final value):
        _sellKey = null;
        // A refresh still on its way would show the position as it was.
        _generation++;
        _timer?.cancel();
        stale.value = false;
        sold.value = value;
        _analytics.track(PositionClosed(ticker: ticker));
      case Err(:final failure):
        sellError.value = failure;
        // The server answered this intent for good: show the position as it
        // is now, and a retry is a new intent.
        if (failure is TradeRejectedFailure ||
            failure is ValidationFailure ||
            failure is NotFoundFailure) {
          _sellKey = null;
          unawaited(reload());
        }
    }
  }

  /// The trade sheet on the position's side. The position is read again
  /// when the sheet closes or gives way to the order result.
  Future<void> buyMore() async {
    final ticker = _ticker;
    final position = _openPosition;
    if (ticker == null || position == null || selling.value) return;
    // More shares make a later sale a new intent.
    _sellKey = null;
    sellError.value = null;
    await _navigation.toNamed(
      Routes.tradeSheetOf(ticker),
      arguments: position.side,
    );
    if (!_closed) await reload();
  }

  /// The market: back to it when it is open below, else it replaces this
  /// page.
  void openMarket() {
    final ticker = _ticker;
    if (ticker == null) return;
    final route = Routes.marketDetailOf(ticker);
    if (!_navigation.backTo(route)) {
      unawaited(_navigation.offNamed(route));
    }
  }

  /// From the not-found state: back to Markets when it is open below, else
  /// Markets alone.
  void openMarkets() {
    if (!_navigation.backTo(Routes.markets)) {
      unawaited(_navigation.offAllNamed(Routes.markets));
    }
  }

  /// After a sale: back to where the user came from.
  void done() => _navigation.back();

  /// Another page covers this screen: the refresh timer pauses (Sprint 19
  /// spec U3).
  void pauseUpdates() {
    _paused = true;
    _timer?.pause();
  }

  /// The screen shows again: the timer resumes, with one refresh if a full
  /// interval passed.
  void resumeUpdates() {
    _paused = false;
    _timer?.resume();
  }

  @override
  void onClose() {
    _closed = true;
    _timer?.cancel();
    super.onClose();
  }
}

import 'dart:async';

import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/practice.dart';
import 'package:foresight/data/repositories/market_repository.dart';
import 'package:foresight/data/repositories/trading_repository.dart';
import 'package:get/get.dart';

/// A settled position's payout (Sprint 4 spec §4): the result, shares,
/// payout, cost and realized P/L, as the server settled them. A position
/// that has not settled shows on the position page instead.
class PayoutViewModel extends GetxController {
  /// `ticker` is null when the route's ticker is not a market ticker: the
  /// page then says the market was not found, and sends nothing.
  PayoutViewModel({
    required this._ticker,
    required this._trading,
    required this._markets,
    required this._navigation,
  });

  final String? _ticker;
  final TradingRepository _trading;
  final MarketRepository _markets;
  final NavigationService _navigation;

  /// The settled position; [ViewEmpty] when the user held none here.
  final Rx<ViewState<PracticePosition>> state = Rx<ViewState<PracticePosition>>(
    const ViewLoading<PracticePosition>(),
  );

  /// The market's title, once read; the page shows the ticker until then.
  final RxnString title = RxnString();

  int _generation = 0;
  bool _closed = false;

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
  }

  /// The position. Retry calls this again.
  Future<void> load() async {
    final ticker = _ticker;
    if (ticker == null) return;
    final generation = ++_generation;
    state.value = const ViewLoading<PracticePosition>();
    final result = await _trading.position(ticker);
    if (_closed || generation != _generation) return;
    switch (result) {
      case Ok(value: final position?) when position.isSettled:
        state.value = ViewData<PracticePosition>(position);
      case Ok(value: _?):
        // Not settled yet, or sold early: the position page shows it.
        _replaceWith(Routes.positionOf(ticker));
      case Ok():
        state.value = const ViewEmpty<PracticePosition>();
      case Err(:final failure):
        state.value = ViewFailure<PracticePosition>(failure);
    }
  }

  Future<void> _loadTitle(String ticker) async {
    final result = await _markets.detail(ticker);
    if (_closed) return;
    if (result case Ok(:final value)) title.value = value.market.title;
  }

  /// Back to [route] when it is open below, else it replaces this page.
  void _replaceWith(String route) {
    if (!_navigation.backTo(route)) {
      unawaited(_navigation.offNamed(route));
    }
  }

  /// From the no-position state.
  void openMarket() {
    final ticker = _ticker;
    if (ticker != null) _replaceWith(Routes.marketDetailOf(ticker));
  }

  /// From the not-found state: back to Markets when it is open below, else
  /// Markets alone.
  void openMarkets() {
    if (!_navigation.backTo(Routes.markets)) {
      unawaited(_navigation.offAllNamed(Routes.markets));
    }
  }

  void done() => _navigation.back();

  @override
  void onClose() {
    _closed = true;
    super.onClose();
  }
}

import 'dart:async';

import 'package:foresight/app/market_titles.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/app/widgets/app_navigation_bar.dart';
import 'package:foresight/core/services/analytics_service.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/core/utils/foreground_timer.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/practice.dart';
import 'package:foresight/data/repositories/market_repository.dart';
import 'package:foresight/data/repositories/trading_repository.dart';
import 'package:get/get.dart';

/// The portfolio's two lists of positions.
enum PositionsTab { open, settled }

/// The practice portfolio (Sprint 4 spec §4), a tab: the balance, the open
/// positions' value and the forecast score, then the open or the settled
/// positions. It refreshes on open, on pull, every 15 s, and when the user
/// comes back from a position. The server decides every number.
class PortfolioViewModel extends GetxController {
  PortfolioViewModel({
    required this._trading,
    required MarketRepository markets,
    required this._navigation,
    required this._analytics,
    this._refreshInterval = defaultRefreshInterval,
  }) : titles = MarketTitles(markets);

  /// How often the portfolio is read again while the page is open.
  static const Duration defaultRefreshInterval = Duration(seconds: 15);

  final TradingRepository _trading;
  final NavigationService _navigation;
  final AnalyticsService _analytics;
  final Duration _refreshInterval;

  /// The positions' market titles.
  final MarketTitles titles;

  final Rx<ViewState<Portfolio>> state = Rx<ViewState<Portfolio>>(
    const ViewLoading<Portfolio>(),
  );

  final Rx<PositionsTab> tab = PositionsTab.open.obs;

  /// A refresh failed: the portfolio on screen may be out of date.
  final RxBool stale = false.obs;

  ForegroundTimer? _timer;
  bool _paused = false;
  int _generation = 0;
  bool _closed = false;
  bool _viewed = false;

  @override
  void onReady() {
    super.onReady();
    // GetX runs onReady after a frame; the page may be gone by then.
    if (_closed) return;
    unawaited(load());
    _timer = ForegroundTimer(_refreshInterval, _tick);
    if (_paused) _timer?.pause();
  }

  /// The portfolio. A failure with nothing on screen shows the error; Retry
  /// calls this again.
  Future<void> load() => _load(silent: false);

  /// Pull to refresh: a failure keeps the portfolio and marks it stale.
  Future<void> reload() => _load(silent: true);

  void _tick() {
    if (state.value is ViewData<Portfolio>) unawaited(reload());
  }

  Future<void> _load({required bool silent}) async {
    final generation = ++_generation;
    final shown = state.value;
    if (!silent && shown is! ViewData<Portfolio>) {
      state.value = const ViewLoading<Portfolio>();
    }
    final result = await _trading.portfolio();
    if (_closed || generation != _generation) return;
    switch (result) {
      case Ok(:final value):
        stale.value = false;
        state.value = ViewData<Portfolio>(value);
        titles.load(value.positions.map((position) => position.ticker));
        if (!_viewed) {
          _viewed = true;
          _analytics.track(const PortfolioViewed());
        }
      case Err(:final failure):
        if (shown is ViewData<Portfolio>) {
          stale.value = true;
        } else if (!silent) {
          state.value = ViewFailure<Portfolio>(failure);
        }
    }
  }

  void showTab(PositionsTab value) {
    if (value != tab.value) tab.value = value;
  }

  /// An open position's page, or a settled one's payout. The portfolio is
  /// read again when the user comes back.
  Future<void> openPosition(PracticePosition position) async {
    final route = position.isSettled
        ? Routes.payoutOf(position.ticker)
        : Routes.positionOf(position.ticker);
    await _navigation.toNamed(route);
    if (!_closed) await reload();
  }

  void openActivity() => unawaited(_navigation.toNamed(Routes.activity));

  /// Invite friends, to compare forecasts with them.
  void openInvite() => unawaited(_navigation.toNamed(Routes.referral));

  /// From the bottom bar: the tab replaces the stack.
  void selectTab(AppTab tab) => unawaited(_navigation.offAllNamed(tab.route));

  /// From an empty list.
  void browseMarkets() => selectTab(AppTab.markets);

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
    titles.close();
    super.onClose();
  }
}

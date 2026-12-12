import 'dart:async';

import 'package:foresight/app/market_titles.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/services/analytics_service.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/ai_brief.dart';
import 'package:foresight/data/repositories/ai_brief_repository.dart';
import 'package:foresight/data/repositories/market_repository.dart';
import 'package:foresight/modules/pro/paywall_source.dart';
import 'package:get/get.dart';

/// The AI brief (Sprint 5 spec §4), Pro only: why the odds moved, key dates,
/// sources and the disclaimer, as the server wrote them.
class AiBriefViewModel extends GetxController {
  AiBriefViewModel({
    required this.ticker,
    required this._briefs,
    required MarketRepository markets,
    required this._navigation,
    required this._analytics,
  }) : titles = MarketTitles(markets);

  /// Null when the route's ticker is not a market ticker.
  final String? ticker;
  final AiBriefRepository _briefs;
  final NavigationService _navigation;
  final AnalyticsService _analytics;

  /// The market's title, for the heading.
  final MarketTitles titles;

  final Rx<ViewState<AiBrief>> state = Rx<ViewState<AiBrief>>(
    const ViewLoading<AiBrief>(),
  );

  var _closed = false;
  var _generation = 0;
  var _tracked = false;

  @override
  void onReady() {
    super.onReady();
    if (_closed) return;
    if (ticker case final ticker?) titles.load(<String>[ticker]);
    unawaited(load());
  }

  @override
  void onClose() {
    _closed = true;
    titles.close();
    super.onClose();
  }

  Future<void> load() async {
    final ticker = this.ticker;
    if (ticker == null) {
      state.value = const ViewFailure<AiBrief>(NotFoundFailure());
      return;
    }
    final generation = ++_generation;
    state.value = const ViewLoading<AiBrief>();
    final result = await _briefs.brief(ticker);
    if (_closed || generation != _generation) return;
    switch (result) {
      case Ok(:final value):
        state.value = ViewData<AiBrief>(value);
        if (!_tracked) {
          _tracked = true;
          _analytics.track(AiBriefViewed(ticker: ticker));
        }
      case Err(failure: ProRequiredFailure()):
        // Pro has ended since the app last asked: the paywall replaces this
        // page.
        unawaited(
          _navigation.offNamed(
            Routes.pro,
            arguments: PaywallSource.briefTeaser,
          ),
        );
      case Err(failure: NotFoundFailure()):
        state.value = const ViewEmpty<AiBrief>();
      case Err(:final failure):
        state.value = ViewFailure<AiBrief>(failure);
    }
  }
}

import 'dart:async';

import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/models/practice.dart';
import 'package:foresight/data/repositories/market_repository.dart';
import 'package:get/get.dart';

/// The order result (Sprint 4 spec §4): what the server filled, with View
/// position and Done. Opened without a fill, such as from a link, it goes to
/// the portfolio instead.
class OrderResultViewModel extends GetxController {
  OrderResultViewModel({
    required this.fill,
    required this._markets,
    required this._navigation,
  });

  /// Null when the page was opened without one.
  final OrderFill? fill;
  final MarketRepository _markets;
  final NavigationService _navigation;

  /// The market's title, once read; the page shows the ticker until then.
  final RxnString title = RxnString();

  bool _closed = false;

  @override
  void onReady() {
    super.onReady();
    // GetX runs onReady after a frame; the page may be gone by then.
    if (_closed) return;
    final fill = this.fill;
    if (fill == null) {
      if (!_navigation.backTo(Routes.portfolio)) {
        unawaited(_navigation.offAllNamed(Routes.portfolio));
      }
      return;
    }
    unawaited(_loadTitle(fill.ticker));
  }

  Future<void> _loadTitle(String ticker) async {
    final result = await _markets.detail(ticker);
    if (_closed) return;
    if (result case Ok(:final value)) title.value = value.market.title;
  }

  /// Back to the position when it is open below (the trade came from its
  /// Buy more); otherwise the position replaces this page.
  void viewPosition() {
    final fill = this.fill;
    if (fill == null) return;
    final route = Routes.positionOf(fill.ticker);
    if (!_navigation.backTo(route)) {
      unawaited(_navigation.offNamed(route));
    }
  }

  /// Back to the page the trade started from: the market, or the position.
  void done() => _navigation.back();

  @override
  void onClose() {
    _closed = true;
    super.onClose();
  }
}

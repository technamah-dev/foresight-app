import 'package:foresight/core/services/analytics_service.dart';
import 'package:foresight/core/services/dialog_service.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/core/utils/validators.dart';
import 'package:foresight/data/repositories/market_repository.dart';
import 'package:foresight/data/repositories/trading_repository.dart';
import 'package:foresight/modules/position/position_view_model.dart';
import 'package:get/get.dart';

/// Checks the route's ticker before anything is sent: one that is not a
/// market ticker reaches the view model as null, and the page says the
/// market was not found.
class PositionBinding extends Bindings {
  @override
  void dependencies() {
    final raw = Get.parameters['ticker'];
    final ticker = raw != null && Validators.isMarketTicker(raw) ? raw : null;
    Get.lazyPut<PositionViewModel>(
      () => PositionViewModel(
        ticker: ticker,
        trading: Get.find<TradingRepository>(),
        markets: Get.find<MarketRepository>(),
        navigation: Get.find<NavigationService>(),
        dialog: Get.find<DialogService>(),
        analytics: Get.find<AnalyticsService>(),
      ),
    );
  }
}

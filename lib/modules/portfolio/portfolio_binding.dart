import 'package:foresight/core/services/analytics_service.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/data/repositories/market_repository.dart';
import 'package:foresight/data/repositories/trading_repository.dart';
import 'package:foresight/modules/portfolio/portfolio_view_model.dart';
import 'package:get/get.dart';

class PortfolioBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<PortfolioViewModel>(
      () => PortfolioViewModel(
        trading: Get.find<TradingRepository>(),
        markets: Get.find<MarketRepository>(),
        navigation: Get.find<NavigationService>(),
        analytics: Get.find<AnalyticsService>(),
      ),
    );
  }
}

import 'package:foresight/core/services/analytics_service.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/core/utils/validators.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/repositories/market_repository.dart';
import 'package:foresight/data/repositories/trading_repository.dart';
import 'package:foresight/modules/trade_sheet/trade_sheet_view_model.dart';
import 'package:get/get.dart';

/// The route's ticker is checked before anything is sent; the side comes
/// from the arguments (Market detail's Buy Yes or Buy No), Yes by default.
class TradeSheetBinding extends Bindings {
  @override
  void dependencies() {
    final raw = Get.parameters['ticker'];
    final ticker = raw != null && Validators.isMarketTicker(raw) ? raw : null;
    final arguments = Get.arguments;
    Get.lazyPut<TradeSheetViewModel>(
      () => TradeSheetViewModel(
        ticker: ticker,
        side: arguments is MarketSide ? arguments : MarketSide.yes,
        markets: Get.find<MarketRepository>(),
        trading: Get.find<TradingRepository>(),
        navigation: Get.find<NavigationService>(),
        analytics: Get.find<AnalyticsService>(),
      ),
    );
  }
}

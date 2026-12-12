import 'package:foresight/data/repositories/market_repository.dart';
import 'package:foresight/data/repositories/trading_repository.dart';
import 'package:foresight/modules/activity/activity_view_model.dart';
import 'package:get/get.dart';

class ActivityBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<ActivityViewModel>(
      () => ActivityViewModel(
        trading: Get.find<TradingRepository>(),
        markets: Get.find<MarketRepository>(),
      ),
    );
  }
}

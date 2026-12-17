import 'package:foresight/core/services/analytics_service.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:foresight/data/realtime/realtime_service.dart';
import 'package:foresight/data/repositories/config_repository.dart';
import 'package:foresight/data/repositories/market_repository.dart';
import 'package:foresight/modules/home/home_view_model.dart';
import 'package:get/get.dart';

class HomeBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<HomeViewModel>(
      () => HomeViewModel(
        markets: Get.find<MarketRepository>(),
        config: Get.find<ConfigRepository>(),
        session: Get.find<SessionService>(),
        realtime: Get.find<RealtimeService>(),
        navigation: Get.find<NavigationService>(),
        analytics: Get.find<AnalyticsService>(),
      ),
    );
  }
}

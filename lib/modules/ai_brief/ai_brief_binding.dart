import 'package:foresight/core/services/analytics_service.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/core/utils/validators.dart';
import 'package:foresight/data/repositories/ai_brief_repository.dart';
import 'package:foresight/data/repositories/market_repository.dart';
import 'package:foresight/modules/ai_brief/ai_brief_view_model.dart';
import 'package:get/get.dart';

/// Checks the route's ticker before anything is sent: one that is not a
/// market ticker reaches the view model as null.
class AiBriefBinding extends Bindings {
  @override
  void dependencies() {
    final raw = Get.parameters['ticker'];
    final ticker = raw != null && Validators.isMarketTicker(raw) ? raw : null;
    Get.lazyPut<AiBriefViewModel>(
      () => AiBriefViewModel(
        ticker: ticker,
        briefs: Get.find<AiBriefRepository>(),
        markets: Get.find<MarketRepository>(),
        navigation: Get.find<NavigationService>(),
        analytics: Get.find<AnalyticsService>(),
      ),
    );
  }
}

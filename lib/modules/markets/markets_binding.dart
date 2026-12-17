import 'package:foresight/core/config/feature_flags.dart';
import 'package:foresight/core/services/analytics_service.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/repositories/config_repository.dart';
import 'package:foresight/data/repositories/market_repository.dart';
import 'package:foresight/modules/markets/markets_view_model.dart';
import 'package:get/get.dart';

/// Markets opens filtered when Home passes a [MarketCategory] as the route's
/// arguments, or a link carries `?category=`.
class MarketsBinding extends Bindings {
  @override
  void dependencies() {
    final arguments = Get.arguments;
    final initialCategory = arguments is MarketCategory
        ? arguments
        : MarketCategory.tryParse(Get.parameters['category'] ?? '');
    Get.lazyPut<MarketsViewModel>(
      () => MarketsViewModel(
        markets: Get.find<MarketRepository>(),
        config: Get.find<ConfigRepository>(),
        flags: Get.find<FeatureFlagService>(),
        navigation: Get.find<NavigationService>(),
        analytics: Get.find<AnalyticsService>(),
        initialCategory: initialCategory,
      ),
    );
  }
}

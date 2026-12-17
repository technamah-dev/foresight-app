import 'package:foresight/core/services/analytics_service.dart';
import 'package:foresight/core/services/dialog_service.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:foresight/core/utils/validators.dart';
import 'package:foresight/data/realtime/realtime_service.dart';
import 'package:foresight/data/repositories/config_repository.dart';
import 'package:foresight/data/repositories/library_repository.dart';
import 'package:foresight/data/repositories/market_repository.dart';
import 'package:foresight/domain/real_money_gate.dart';
import 'package:foresight/modules/market_detail/market_detail_view_model.dart';
import 'package:get/get.dart';

/// Checks the route's ticker before anything is sent: one that is not a
/// market ticker reaches the view model as null, and the screen says the
/// market was not found.
class MarketDetailBinding extends Bindings {
  @override
  void dependencies() {
    final raw = Get.parameters['ticker'];
    final ticker = raw != null && Validators.isMarketTicker(raw) ? raw : null;
    Get.lazyPut<MarketDetailViewModel>(
      () => MarketDetailViewModel(
        ticker: ticker,
        library: Get.isRegistered<LibraryRepository>()
            ? Get.find<LibraryRepository>()
            : null,
        dialog: Get.isRegistered<DialogService>()
            ? Get.find<DialogService>()
            : null,
        markets: Get.find<MarketRepository>(),
        config: Get.find<ConfigRepository>(),
        session: Get.find<SessionService>(),
        realtime: Get.find<RealtimeService>(),
        navigation: Get.find<NavigationService>(),
        analytics: Get.find<AnalyticsService>(),
        gate: Get.find<RealMoneyGate>(),
      ),
    );
  }
}

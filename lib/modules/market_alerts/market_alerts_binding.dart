import 'package:foresight/app/startup/push_notifications.dart';
import 'package:foresight/core/services/analytics_service.dart';
import 'package:foresight/core/services/dialog_service.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/core/services/push_service.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:foresight/core/utils/validators.dart';
import 'package:foresight/data/repositories/alerts_repository.dart';
import 'package:foresight/data/repositories/market_repository.dart';
import 'package:foresight/modules/market_alerts/market_alerts_view_model.dart';
import 'package:get/get.dart';

/// Checks the route's ticker before anything is sent: one that is not a
/// market ticker reaches the view model as null.
class MarketAlertsBinding extends Bindings {
  @override
  void dependencies() {
    final raw = Get.parameters['ticker'];
    final ticker = raw != null && Validators.isMarketTicker(raw) ? raw : null;
    Get.lazyPut<MarketAlertsViewModel>(
      () => MarketAlertsViewModel(
        ticker: ticker,
        alerts: Get.find<AlertsRepository>(),
        markets: Get.find<MarketRepository>(),
        session: Get.find<SessionService>(),
        push: Get.find<PushService>(),
        registerDevice: Get.find<DeviceRegistration>().register,
        navigation: Get.find<NavigationService>(),
        dialog: Get.find<DialogService>(),
        analytics: Get.find<AnalyticsService>(),
      ),
    );
  }
}

import 'package:foresight/app/startup/push_notifications.dart';
import 'package:foresight/core/services/analytics_service.dart';
import 'package:foresight/core/services/dialog_service.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/core/services/push_service.dart';
import 'package:foresight/data/repositories/alerts_repository.dart';
import 'package:foresight/data/repositories/market_repository.dart';
import 'package:foresight/modules/alerts/alerts_view_model.dart';
import 'package:get/get.dart';

class AlertsBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<AlertsViewModel>(
      () => AlertsViewModel(
        alerts: Get.find<AlertsRepository>(),
        markets: Get.find<MarketRepository>(),
        push: Get.find<PushService>(),
        registerDevice: Get.find<DeviceRegistration>().register,
        navigation: Get.find<NavigationService>(),
        dialog: Get.find<DialogService>(),
        analytics: Get.find<AnalyticsService>(),
      ),
    );
  }
}

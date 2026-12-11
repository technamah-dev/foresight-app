import 'package:foresight/core/services/analytics_service.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/modules/welcome/welcome_view_model.dart';
import 'package:get/get.dart';

class WelcomeBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<WelcomeViewModel>(
      () => WelcomeViewModel(
        navigation: Get.find<NavigationService>(),
        analytics: Get.find<AnalyticsService>(),
      ),
    );
  }
}

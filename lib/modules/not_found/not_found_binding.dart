import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/modules/not_found/not_found_view_model.dart';
import 'package:get/get.dart';

class NotFoundBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<NotFoundViewModel>(
      () => NotFoundViewModel(navigation: Get.find<NavigationService>()),
    );
  }
}

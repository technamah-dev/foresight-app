import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/data/models/practice.dart';
import 'package:foresight/data/repositories/market_repository.dart';
import 'package:foresight/modules/order_result/order_result_view_model.dart';
import 'package:get/get.dart';

/// The fill comes from the arguments (the trade sheet's answer); anything
/// else, such as a link, reaches the view model as null.
class OrderResultBinding extends Bindings {
  @override
  void dependencies() {
    final arguments = Get.arguments;
    Get.lazyPut<OrderResultViewModel>(
      () => OrderResultViewModel(
        fill: arguments is OrderFill ? arguments : null,
        markets: Get.find<MarketRepository>(),
        navigation: Get.find<NavigationService>(),
      ),
    );
  }
}

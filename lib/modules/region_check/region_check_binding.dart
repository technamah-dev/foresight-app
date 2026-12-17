import 'package:foresight/core/services/analytics_service.dart';
import 'package:foresight/core/services/dialog_service.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:foresight/data/repositories/account_repository.dart';
import 'package:foresight/data/repositories/eligibility_repository.dart';
import 'package:foresight/modules/region_check/region_check_view_model.dart';
import 'package:get/get.dart';

class RegionCheckBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<RegionCheckViewModel>(
      () => RegionCheckViewModel(
        eligibility: Get.find<EligibilityRepository>(),
        account: Get.find<AccountRepository>(),
        session: Get.find<SessionManager>(),
        navigation: Get.find<NavigationService>(),
        dialog: Get.find<DialogService>(),
        analytics: Get.find<AnalyticsService>(),
      ),
    );
  }
}

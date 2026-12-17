import 'package:foresight/core/services/analytics_service.dart';
import 'package:foresight/core/services/dialog_service.dart';
import 'package:foresight/data/repositories/referrals_repository.dart';
import 'package:foresight/modules/referral/referral_view_model.dart';
import 'package:get/get.dart';

class ReferralBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<ReferralViewModel>(
      () => ReferralViewModel(
        referrals: Get.find<ReferralsRepository>(),
        dialog: Get.find<DialogService>(),
        analytics: Get.find<AnalyticsService>(),
      ),
    );
  }
}

import 'package:foresight/core/services/analytics_service.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/data/repositories/account_repository.dart';
import 'package:foresight/data/repositories/config_repository.dart';
import 'package:foresight/data/repositories/eligibility_repository.dart';
import 'package:foresight/domain/onboarding_flow.dart';
import 'package:foresight/modules/age_risk/age_risk_view_model.dart';
import 'package:get/get.dart';

class AgeRiskBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<AgeRiskViewModel>(
      () => AgeRiskViewModel(
        config: Get.find<ConfigRepository>(),
        eligibility: Get.find<EligibilityRepository>(),
        account: Get.find<AccountRepository>(),
        flow: Get.find<OnboardingFlow>(),
        navigation: Get.find<NavigationService>(),
        analytics: Get.find<AnalyticsService>(),
      ),
    );
  }
}

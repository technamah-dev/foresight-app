import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:foresight/data/repositories/config_repository.dart';
import 'package:foresight/domain/onboarding_flow.dart';
import 'package:foresight/modules/launch/launch_view_model.dart';
import 'package:get/get.dart';

class LaunchBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<LaunchViewModel>(
      () => LaunchViewModel(
        config: Get.find<ConfigRepository>(),
        session: Get.find<SessionManager>(),
        flow: Get.find<OnboardingFlow>(),
        navigation: Get.find<NavigationService>(),
      ),
    );
  }
}

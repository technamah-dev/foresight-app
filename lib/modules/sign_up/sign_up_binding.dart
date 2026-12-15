import 'package:foresight/core/services/analytics_service.dart';
import 'package:foresight/core/services/dialog_service.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/core/services/privacy_policy_service.dart';
import 'package:foresight/data/repositories/auth_repository.dart';
import 'package:foresight/modules/sign_up/sign_up_view_model.dart';
import 'package:get/get.dart';

class SignUpBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<SignUpViewModel>(
      () => SignUpViewModel(
        auth: Get.find<AuthRepository>(),
        navigation: Get.find<NavigationService>(),
        privacyPolicy: PrivacyPolicyService(dialog: Get.find<DialogService>()),
        analytics: Get.find<AnalyticsService>(),
      ),
    );
  }
}

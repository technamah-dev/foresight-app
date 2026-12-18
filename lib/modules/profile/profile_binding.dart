import 'package:foresight/core/security/app_lock_service.dart';
import 'package:foresight/core/security/biometric_service.dart';
import 'package:foresight/core/services/dialog_service.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/core/services/privacy_policy_service.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:foresight/core/services/theme_service.dart';
import 'package:foresight/data/repositories/account_repository.dart';
import 'package:foresight/domain/real_money_gate.dart';
import 'package:foresight/modules/profile/profile_view_model.dart';
import 'package:get/get.dart';

class ProfileBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<ProfileViewModel>(
      () => ProfileViewModel(
        account: Get.find<AccountRepository>(),
        session: Get.find<SessionManager>(),
        appLock: Get.find<AppLockService>(),
        biometrics: Get.find<BiometricService>(),
        navigation: Get.find<NavigationService>(),
        privacyPolicy: PrivacyPolicyService(dialog: Get.find<DialogService>()),
        dialog: Get.find<DialogService>(),
        gate: Get.find<RealMoneyGate>(),
        theme: Get.find<ThemeService>(),
      ),
    );
  }
}

import 'package:foresight/core/security/biometric_service.dart';
import 'package:foresight/core/services/analytics_service.dart';
import 'package:foresight/core/services/dialog_service.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/data/repositories/account_repository.dart';
import 'package:foresight/modules/account_deletion/account_deletion_view_model.dart';
import 'package:get/get.dart';

class AccountDeletionBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<AccountDeletionViewModel>(
      () => AccountDeletionViewModel(
        account: Get.find<AccountRepository>(),
        biometrics: Get.find<BiometricService>(),
        navigation: Get.find<NavigationService>(),
        dialog: Get.find<DialogService>(),
        analytics: Get.find<AnalyticsService>(),
      ),
    );
  }
}

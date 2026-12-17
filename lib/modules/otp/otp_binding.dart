import 'package:foresight/core/services/analytics_service.dart';
import 'package:foresight/core/services/dialog_service.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/data/models/otp_challenge.dart';
import 'package:foresight/data/repositories/auth_repository.dart';
import 'package:foresight/modules/otp/otp_view_model.dart';
import 'package:get/get.dart';

class OtpBinding extends Bindings {
  @override
  void dependencies() {
    // Only Sign up passes a challenge; a deep link brings none.
    final arguments = Get.arguments;
    Get.lazyPut<OtpViewModel>(
      () => OtpViewModel(
        challenge: arguments is OtpChallenge ? arguments : null,
        auth: Get.find<AuthRepository>(),
        navigation: Get.find<NavigationService>(),
        dialog: Get.find<DialogService>(),
        analytics: Get.find<AnalyticsService>(),
      ),
    );
  }
}

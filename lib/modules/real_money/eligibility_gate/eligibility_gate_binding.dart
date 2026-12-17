import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:foresight/data/repositories/eligibility_repository.dart';
import 'package:foresight/domain/real_money_gate.dart';
import 'package:foresight/modules/real_money/eligibility_gate/eligibility_gate_view_model.dart';
import 'package:get/get.dart';

class EligibilityGateBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<EligibilityGateViewModel>(
      () => EligibilityGateViewModel(
        eligibility: Get.find<EligibilityRepository>(),
        session: Get.find<SessionManager>(),
        gate: Get.find<RealMoneyGate>(),
        navigation: Get.find<NavigationService>(),
      ),
    );
  }
}

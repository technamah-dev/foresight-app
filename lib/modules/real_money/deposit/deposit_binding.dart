import 'package:foresight/core/services/dialog_service.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/data/repositories/impl/kalshi_tsv_real_money_repository.dart';
import 'package:foresight/domain/real_money_gate.dart';
import 'package:foresight/modules/real_money/deposit/deposit_view_model.dart';
import 'package:get/get.dart';

class DepositBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<DepositViewModel>(
      () => DepositViewModel(
        // Phase 2's only implementation, the stub; Phase 1 never registers it.
        money: const KalshiTsvRealMoneyRepository(),
        navigation: Get.find<NavigationService>(),
        gate: Get.find<RealMoneyGate>(),
        dialog: Get.find<DialogService>(),
      ),
    );
  }
}

import 'package:foresight/core/services/dialog_service.dart';
import 'package:foresight/data/repositories/impl/kalshi_tsv_real_money_repository.dart';
import 'package:foresight/domain/real_money_gate.dart';
import 'package:foresight/modules/real_money/kyc/kyc_view_model.dart';
import 'package:get/get.dart';

class KycBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<KycViewModel>(
      () => KycViewModel(
        // Phase 2's only implementation, the stub; Phase 1 never registers it.
        money: const KalshiTsvRealMoneyRepository(),
        gate: Get.find<RealMoneyGate>(),
        dialog: Get.find<DialogService>(),
      ),
    );
  }
}

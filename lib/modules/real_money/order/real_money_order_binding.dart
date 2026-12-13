import 'package:foresight/core/security/biometric_service.dart';
import 'package:foresight/core/services/dialog_service.dart';
import 'package:foresight/core/utils/validators.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/repositories/impl/kalshi_tsv_real_money_repository.dart';
import 'package:foresight/data/repositories/market_repository.dart';
import 'package:foresight/domain/real_money_gate.dart';
import 'package:foresight/modules/real_money/order/real_money_order_view_model.dart';
import 'package:get/get.dart';

/// The route's ticker is checked before anything is sent; the side comes
/// from the arguments, Yes by default.
class RealMoneyOrderBinding extends Bindings {
  @override
  void dependencies() {
    final raw = Get.parameters['ticker'];
    final ticker = raw != null && Validators.isMarketTicker(raw) ? raw : null;
    final arguments = Get.arguments;
    Get.lazyPut<RealMoneyOrderViewModel>(
      () => RealMoneyOrderViewModel(
        ticker: ticker,
        side: arguments is MarketSide ? arguments : MarketSide.yes,
        markets: Get.find<MarketRepository>(),
        // Phase 2's only implementation, the stub; Phase 1 never registers it.
        money: const KalshiTsvRealMoneyRepository(),
        gate: Get.find<RealMoneyGate>(),
        biometrics: Get.find<BiometricService>(),
        dialog: Get.find<DialogService>(),
      ),
    );
  }
}

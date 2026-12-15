import 'package:foresight/core/security/rasp_service.dart';
import 'package:foresight/core/services/analytics_service.dart';
import 'package:foresight/core/services/dialog_service.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/core/services/purchases_service.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:foresight/data/repositories/account_repository.dart';
import 'package:foresight/data/repositories/config_repository.dart';
import 'package:foresight/modules/pro/paywall_source.dart';
import 'package:foresight/modules/pro/pro_view_model.dart';
import 'package:get/get.dart';

/// The route's argument says where the paywall was opened from; anything
/// else is no source.
class ProBinding extends Bindings {
  @override
  void dependencies() {
    final source = switch (Get.arguments) {
      final PaywallSource source => source,
      _ => null,
    };
    Get.lazyPut<ProViewModel>(
      () => ProViewModel(
        source: source,
        account: Get.find<AccountRepository>(),
        config: Get.find<ConfigRepository>(),
        rasp: Get.find<RaspService>(),
        purchases: Get.find<PurchasesService>(),
        session: Get.find<SessionManager>(),
        navigation: Get.find<NavigationService>(),
        dialog: Get.find<DialogService>(),
        analytics: Get.find<AnalyticsService>(),
      ),
    );
  }
}

import 'package:foresight/app/startup/session_reminder_service.dart';
import 'package:foresight/core/services/dialog_service.dart';
import 'package:foresight/data/repositories/limits_repository.dart';
import 'package:foresight/domain/real_money_gate.dart';
import 'package:foresight/modules/limits/limits_view_model.dart';
import 'package:get/get.dart';

class LimitsBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<LimitsViewModel>(
      () => LimitsViewModel(
        limits: Get.find<LimitsRepository>(),
        reminders: Get.find<SessionReminderService>(),
        dialog: Get.find<DialogService>(),
        gate: Get.find<RealMoneyGate>(),
      ),
    );
  }
}

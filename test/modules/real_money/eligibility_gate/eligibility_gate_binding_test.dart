import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/modules/real_money/eligibility_gate/eligibility_gate_binding.dart';
import 'package:foresight/modules/real_money/eligibility_gate/eligibility_gate_view_model.dart';
import 'package:get/get.dart';

import '../../../helpers/test_initial_binding.dart';

void main() {
  tearDown(Get.reset);

  test('registers the view model lazily, from the registered services', () {
    TestInitialBinding().dependencies();
    EligibilityGateBinding().dependencies();

    expect(Get.isPrepared<EligibilityGateViewModel>(), isTrue);
    expect(
      Get.find<EligibilityGateViewModel>(),
      isA<EligibilityGateViewModel>(),
    );
  });
}

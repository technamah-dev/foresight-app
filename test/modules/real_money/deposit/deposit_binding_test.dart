import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/modules/real_money/deposit/deposit_binding.dart';
import 'package:foresight/modules/real_money/deposit/deposit_view_model.dart';
import 'package:get/get.dart';

import '../../../helpers/test_initial_binding.dart';

void main() {
  tearDown(Get.reset);

  test('registers the view model lazily, from the registered services', () {
    TestInitialBinding().dependencies();
    DepositBinding().dependencies();

    expect(Get.isPrepared<DepositViewModel>(), isTrue);
    expect(Get.find<DepositViewModel>(), isA<DepositViewModel>());
  });
}

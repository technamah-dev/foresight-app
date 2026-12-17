import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/modules/real_money/withdraw/withdraw_binding.dart';
import 'package:foresight/modules/real_money/withdraw/withdraw_view_model.dart';
import 'package:get/get.dart';

import '../../../helpers/test_initial_binding.dart';

void main() {
  tearDown(Get.reset);

  test('registers the view model lazily, from the registered services', () {
    TestInitialBinding().dependencies();
    WithdrawBinding().dependencies();

    expect(Get.isPrepared<WithdrawViewModel>(), isTrue);
    expect(Get.find<WithdrawViewModel>(), isA<WithdrawViewModel>());
  });
}

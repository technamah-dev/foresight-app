import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/modules/real_money/kyc/kyc_binding.dart';
import 'package:foresight/modules/real_money/kyc/kyc_view_model.dart';
import 'package:get/get.dart';

import '../../../helpers/test_initial_binding.dart';

void main() {
  tearDown(Get.reset);

  test('registers the view model lazily, from the registered services', () {
    TestInitialBinding().dependencies();
    KycBinding().dependencies();

    expect(Get.isPrepared<KycViewModel>(), isTrue);
    expect(Get.find<KycViewModel>(), isA<KycViewModel>());
  });
}

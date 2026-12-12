import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/modules/not_found/not_found_binding.dart';
import 'package:foresight/modules/not_found/not_found_view_model.dart';
import 'package:get/get.dart';

import '../../helpers/fake_navigation_service.dart';
import '../../helpers/test_initial_binding.dart';

void main() {
  tearDown(Get.reset);

  test('registers the view model lazily', () {
    TestInitialBinding().dependencies();

    NotFoundBinding().dependencies();

    expect(Get.isPrepared<NotFoundViewModel>(), isTrue);
    expect(Get.isRegistered<NotFoundViewModel>(), isTrue);
  });

  test('gives the view model the registered NavigationService', () {
    final navigation = FakeNavigationService();
    TestInitialBinding(navigation: navigation).dependencies();
    NotFoundBinding().dependencies();

    Get.find<NotFoundViewModel>().goHome();

    expect(navigation.calls, <NavigationCall>[
      (method: 'backToRoot', route: null, arguments: null),
      (method: 'offAllNamed', route: Routes.home, arguments: null),
    ]);
  });
}

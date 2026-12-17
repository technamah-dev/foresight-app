import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/realtime/realtime_service.dart';
import 'package:foresight/modules/home/home_binding.dart';
import 'package:foresight/modules/home/home_view_model.dart';
import 'package:get/get.dart';

import '../../helpers/fake_navigation_service.dart';
import '../../helpers/fake_realtime_service.dart';
import '../../helpers/fake_session_service.dart';
import '../../helpers/test_initial_binding.dart';

void main() {
  tearDown(Get.reset);

  test('registers the view model lazily', () {
    TestInitialBinding().dependencies();

    HomeBinding().dependencies();

    expect(Get.isPrepared<HomeViewModel>(), isTrue);
    expect(Get.isRegistered<HomeViewModel>(), isTrue);
  });

  test('gives the view model the registered services', () {
    final navigation = FakeNavigationService();
    TestInitialBinding(
      navigation: navigation,
      session: FakeSessionService(isPro: true),
      realtime: FakeRealtimeService(status: RealtimeStatus.live),
    ).dependencies();
    HomeBinding().dependencies();

    final viewModel = Get.find<HomeViewModel>()
      ..openCategory(MarketCategory.weather);

    expect(viewModel.showProBanner, isFalse);
    expect(navigation.calls, <NavigationCall>[
      (
        method: 'offAllNamed',
        route: Routes.markets,
        arguments: MarketCategory.weather,
      ),
    ]);
  });
}

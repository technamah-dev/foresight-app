import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/modules/markets/markets_binding.dart';
import 'package:foresight/modules/markets/markets_view_model.dart';
import 'package:get/get.dart';

import '../../helpers/test_initial_binding.dart';

void main() {
  tearDown(Get.reset);

  test('registers the view model lazily', () {
    TestInitialBinding().dependencies();

    MarketsBinding().dependencies();

    expect(Get.isPrepared<MarketsViewModel>(), isTrue);
    expect(Get.find<MarketsViewModel>().category.value, isNull);
  });

  /// Opens Markets through GetX's router, so the binding reads real route
  /// arguments and parameters.
  Future<MarketsViewModel> openWith(
    WidgetTester tester,
    String route, {
    Object? arguments,
  }) async {
    TestInitialBinding().dependencies();
    await tester.pumpWidget(
      GetMaterialApp(
        initialRoute: '/start',
        getPages: <GetPage<Object?>>[
          GetPage<Object?>(name: '/start', page: SizedBox.new),
          GetPage<Object?>(
            name: Routes.markets,
            page: SizedBox.new,
            binding: MarketsBinding(),
          ),
        ],
      ),
    );
    unawaited(Get.toNamed<Object?>(route, arguments: arguments));
    await tester.pumpAndSettle();
    return Get.find<MarketsViewModel>();
  }

  testWidgets('a category passed by Home opens the list filtered', (
    tester,
  ) async {
    final viewModel = await openWith(
      tester,
      Routes.markets,
      arguments: MarketCategory.crypto,
    );
    expect(viewModel.category.value, MarketCategory.crypto);
  });

  testWidgets('a link with ?category= opens the list filtered', (tester) async {
    final viewModel = await openWith(
      tester,
      '${Routes.markets}?category=weather',
    );
    expect(viewModel.category.value, MarketCategory.weather);
  });

  testWidgets('anything else opens the whole list', (tester) async {
    final viewModel = await openWith(
      tester,
      '${Routes.markets}?category=nope',
      arguments: 'crypto',
    );
    expect(viewModel.category.value, isNull);
  });
}

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/app/theme/app_theme.dart';
import 'package:foresight/app/translations/app_translations.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/repositories/market_repository.dart';
import 'package:foresight/modules/real_money/order/real_money_order_binding.dart';
import 'package:foresight/modules/real_money/order/real_money_order_view.dart';
import 'package:foresight/modules/real_money/order/real_money_order_view_model.dart';
import 'package:get/get.dart';

import '../../../app/widgets/market_test_data.dart';
import '../../../helpers/fake_market_repository.dart';
import '../../../helpers/test_initial_binding.dart';

void main() {
  late FakeMarketRepository markets;

  setUp(() {
    markets = FakeMarketRepository()
      ..onDetail = ((_) =>
          Ok<MarketDetail>(MarketDetail(market: sampleMarket())));
  });

  tearDown(Get.reset);

  /// Opens [route] through GetX's router, so the binding reads the real
  /// `:ticker` parameter and the arguments.
  Future<RealMoneyOrderViewModel> openRoute(
    WidgetTester tester,
    String route, {
    Object? arguments,
  }) async {
    TestInitialBinding().dependencies();
    Get.replace<MarketRepository>(markets);
    await tester.pumpWidget(
      GetMaterialApp(
        theme: AppTheme.light,
        translations: AppTranslations(),
        locale: AppTranslations.locale,
        initialRoute: '/start',
        getPages: <GetPage<Object?>>[
          GetPage<Object?>(name: '/start', page: SizedBox.new),
          GetPage<Object?>(
            name: Routes.realMoneyOrder,
            page: RealMoneyOrderView.new,
            binding: RealMoneyOrderBinding(),
          ),
        ],
      ),
    );
    unawaited(Get.toNamed<Object?>(route, arguments: arguments));
    await tester.pumpAndSettle();
    return Get.find<RealMoneyOrderViewModel>();
  }

  testWidgets('a market ticker in the route loads that market, on the side '
      'it was opened with', (tester) async {
    final viewModel = await openRoute(
      tester,
      Routes.realMoneyOrderOf('SAMPLE-IDX-27JAN13'),
      arguments: MarketSide.no,
    );

    expect(markets.detailCalls.map((call) => call.$1), <String>[
      'SAMPLE-IDX-27JAN13',
    ]);
    expect(viewModel.market.value, isA<ViewData<MarketDetail>>());
    expect(viewModel.side.value, MarketSide.no);
  });

  testWidgets('without a side it starts on Yes', (tester) async {
    final viewModel = await openRoute(
      tester,
      Routes.realMoneyOrderOf('SAMPLE-IDX-27JAN13'),
    );

    expect(viewModel.side.value, MarketSide.yes);
  });

  testWidgets('a ticker that fails the check is not found, with nothing '
      'sent', (tester) async {
    final viewModel = await openRoute(
      tester,
      Routes.realMoneyOrderOf('sample-lowercase'),
    );

    expect(markets.detailCalls, isEmpty);
    expect(viewModel.market.value, isA<ViewFailure<MarketDetail>>());
  });
}

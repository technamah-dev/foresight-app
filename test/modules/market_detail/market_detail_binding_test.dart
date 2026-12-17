import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/app/theme/app_theme.dart';
import 'package:foresight/app/translations/app_translations.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/candle.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/realtime/realtime_service.dart';
import 'package:foresight/data/repositories/config_repository.dart';
import 'package:foresight/data/repositories/market_repository.dart';
import 'package:foresight/modules/market_detail/market_detail_binding.dart';
import 'package:foresight/modules/market_detail/market_detail_view.dart';
import 'package:foresight/modules/market_detail/market_detail_view_model.dart';
import 'package:get/get.dart';

import '../../helpers/fake_market_repository.dart';
import '../../helpers/fake_realtime_service.dart';
import '../../helpers/test_initial_binding.dart';
import 'market_detail_view_model_test.dart' show detail, series, ticker;

void main() {
  late FakeMarketRepository markets;

  setUp(() {
    markets = FakeMarketRepository()
      ..onDetail = ((_) => Ok<MarketDetail>(detail()))
      ..onCandles = ((_, range) =>
          Ok<CandleSeries>(series(range, <int>[1, 2])));
  });

  tearDown(Get.reset);

  test('registers the view model lazily', () {
    TestInitialBinding().dependencies();

    MarketDetailBinding().dependencies();

    expect(Get.isPrepared<MarketDetailViewModel>(), isTrue);
  });

  /// Opens [route] through GetX's router to the real screen, so the binding
  /// reads the real `:ticker` parameter and the view model starts as it
  /// does in the app.
  Future<MarketDetailViewModel> openRoute(
    WidgetTester tester,
    String route,
  ) async {
    TestInitialBinding(
      realtime: FakeRealtimeService(status: RealtimeStatus.live),
    ).dependencies();
    Get
      ..replace<MarketRepository>(markets)
      ..replace<ConfigRepository>(FakeConfigRepository());
    await tester.pumpWidget(
      GetMaterialApp(
        theme: AppTheme.light,
        translations: AppTranslations(),
        locale: AppTranslations.locale,
        initialRoute: '/start',
        getPages: <GetPage<Object?>>[
          GetPage<Object?>(name: '/start', page: SizedBox.new),
          GetPage<Object?>(
            name: Routes.marketDetail,
            page: MarketDetailView.new,
            binding: MarketDetailBinding(),
          ),
        ],
      ),
    );
    unawaited(Get.toNamed<Object?>(route));
    await tester.pumpAndSettle();
    return Get.find<MarketDetailViewModel>();
  }

  testWidgets('a market ticker in the route loads that market', (tester) async {
    final viewModel = await openRoute(tester, Routes.marketDetailOf(ticker));

    expect(markets.detailCalls.map((call) => call.$1), <String>[ticker]);
    expect(viewModel.state.value, isA<ViewData<MarketDetail>>());
    expect(find.text('42% chance'), findsOneWidget);
    viewModel.onClose();
  });

  for (final bad in <String>['sample-lowercase', '-STARTS-WITH-DASH']) {
    testWidgets('"$bad" is not found, with nothing sent', (tester) async {
      final viewModel = await openRoute(tester, Routes.marketDetailOf(bad));

      expect(markets.detailCalls, isEmpty);
      expect(markets.candleCalls, isEmpty);
      expect(viewModel.state.value, isA<ViewFailure<MarketDetail>>());
      expect(find.text('Market not found'), findsOneWidget);
    });
  }
}

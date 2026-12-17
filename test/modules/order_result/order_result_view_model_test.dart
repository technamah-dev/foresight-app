import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/points.dart';
import 'package:foresight/data/models/practice.dart';
import 'package:foresight/modules/order_result/order_result_view_model.dart';

import '../../helpers/fake_market_repository.dart';
import '../../helpers/fake_navigation_service.dart';
import '../../helpers/fake_trading_repository.dart';
import '../market_detail/market_detail_view_model_test.dart'
    show detail, ticker;

/// 116 Yes shares in [ticker] at 0.43, for 49.88 points.
final OrderFill fill = sampleFill(
  OrderRequest(ticker: ticker, side: MarketSide.yes, amount: Points.whole(50)),
);

void main() {
  late FakeMarketRepository markets;
  late FakeNavigationService navigation;

  OrderResultViewModel make({OrderFill? fill}) {
    final viewModel = OrderResultViewModel(
      fill: fill,
      markets: markets,
      navigation: navigation,
    );
    addTearDown(viewModel.onClose);
    return viewModel;
  }

  setUp(() {
    markets = FakeMarketRepository()
      ..onDetail = ((_) => Ok<MarketDetail>(detail()));
    navigation = FakeNavigationService();
  });

  test('the sample fill is the one the screens show', () {
    expect(fill.contracts, 116);
    expect(fill.cost, Points(4988));
  });

  test("reads the market's title; the ticker shows until then", () async {
    final viewModel = make(fill: fill)..onReady();
    expect(viewModel.title.value, isNull);
    await pumpEventQueue();

    expect(viewModel.title.value, detail().market.title);
    expect(markets.detailCalls, <(String, bool)>[(ticker, false)]);
    expect(navigation.calls, isEmpty);
  });

  test('a failed title read keeps the ticker', () async {
    markets.onDetail = (_) => const Err<MarketDetail>(NetworkFailure());
    final viewModel = make(fill: fill)..onReady();
    await pumpEventQueue();

    expect(viewModel.title.value, isNull);
  });

  test('a title that comes after the page closed is dropped', () async {
    markets.holdDetail = true;
    final viewModel = make(fill: fill)..onReady();
    await pumpEventQueue();
    viewModel.onClose();
    markets.heldDetails.single.complete(Ok<MarketDetail>(detail()));
    await pumpEventQueue();

    expect(viewModel.title.value, isNull);
  });

  test('onReady after the page closed starts nothing', () async {
    make(fill: fill)
      ..onClose()
      ..onReady();
    make()
      ..onClose()
      ..onReady();
    await pumpEventQueue();

    expect(markets.detailCalls, isEmpty);
    expect(navigation.calls, isEmpty);
  });

  test('without a fill it goes to the portfolio, alone', () async {
    final viewModel = make()..onReady();
    await pumpEventQueue();

    expect(navigation.calls, <NavigationCall>[
      (method: 'backTo', route: Routes.portfolio, arguments: null),
      (method: 'offAllNamed', route: Routes.portfolio, arguments: null),
    ]);
    expect(markets.detailCalls, isEmpty);

    navigation.calls.clear();
    viewModel.viewPosition();
    expect(navigation.calls, isEmpty);
  });

  test('without a fill, back to the portfolio when it is open', () async {
    navigation.openRoutes.add(Routes.portfolio);
    make().onReady();
    await pumpEventQueue();

    expect(navigation.calls, <NavigationCall>[
      (method: 'backTo', route: Routes.portfolio, arguments: null),
    ]);
  });

  test('View position replaces this page with the position', () {
    make(fill: fill).viewPosition();

    expect(navigation.calls, <NavigationCall>[
      (method: 'backTo', route: Routes.positionOf(ticker), arguments: null),
      (method: 'offNamed', route: Routes.positionOf(ticker), arguments: null),
    ]);
  });

  test('View position goes back to the position open below (Buy more)', () {
    navigation.openRoutes.add(Routes.positionOf(ticker));
    make(fill: fill).viewPosition();

    expect(navigation.calls, <NavigationCall>[
      (method: 'backTo', route: Routes.positionOf(ticker), arguments: null),
    ]);
  });

  test('Done goes back', () {
    make(fill: fill).done();

    expect(navigation.calls.single.method, 'back');
  });
}

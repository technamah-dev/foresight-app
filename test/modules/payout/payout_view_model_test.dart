import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/practice.dart';
import 'package:foresight/modules/payout/payout_view_model.dart';

import '../../helpers/fake_market_repository.dart';
import '../../helpers/fake_navigation_service.dart';
import '../../helpers/fake_trading_repository.dart';
import '../market_detail/market_detail_view_model_test.dart'
    show detail, ticker;
import '../position/position_view_model_test.dart' show position;

/// A settled position in [ticker]: 100 [side] shares at 0.42; the market
/// resolved Yes.
PracticePosition settled({MarketSide side = MarketSide.yes}) => position(
  side: side,
  status: PositionStatus.settled,
  result: MarketSide.yes,
);

void main() {
  late FakeTradingRepository trading;
  late FakeMarketRepository markets;
  late FakeNavigationService navigation;

  PayoutViewModel make({String? id = ticker}) {
    final viewModel = PayoutViewModel(
      ticker: id,
      trading: trading,
      markets: markets,
      navigation: navigation,
    );
    addTearDown(viewModel.onClose);
    return viewModel;
  }

  Future<PayoutViewModel> ready() async {
    final viewModel = make()..onReady();
    await pumpEventQueue();
    return viewModel;
  }

  setUp(() {
    trading = FakeTradingRepository()
      ..onPosition = ((_) => Ok<PracticePosition?>(settled()));
    markets = FakeMarketRepository()
      ..onDetail = ((_) => Ok<MarketDetail>(detail()));
    navigation = FakeNavigationService();
  });

  test('a ticker that is not one is "not found", with nothing sent', () async {
    final viewModel = make(id: null)..onReady();
    await viewModel.load();
    viewModel.openMarket();

    expect(
      viewModel.state.value,
      isA<ViewFailure<PracticePosition>>().having(
        (state) => state.failure,
        'failure',
        isA<NotFoundFailure>(),
      ),
    );
    expect(trading.positionCalls, isEmpty);
    expect(markets.detailCalls, isEmpty);
    expect(navigation.calls, isEmpty);

    viewModel.openMarkets();
    expect(navigation.calls.map((call) => call.method), <String>[
      'backTo',
      'offAllNamed',
    ]);
    navigation
      ..calls.clear()
      ..openRoutes.add(Routes.markets);
    viewModel.openMarkets();
    expect(navigation.calls.single.method, 'backTo');
  });

  test("shows the settled position and the market's title", () async {
    final viewModel = make()..onReady();
    expect(viewModel.state.value, isA<ViewLoading<PracticePosition>>());
    await pumpEventQueue();

    final shown = viewModel.state.value as ViewData<PracticePosition>;
    expect(shown.data.isSettled, isTrue);
    expect(viewModel.title.value, detail().market.title);
    expect(trading.positionCalls, <String>[ticker]);
    expect(navigation.calls, isEmpty);
  });

  test('a failed title read keeps the ticker', () async {
    markets.onDetail = (_) => const Err<MarketDetail>(NetworkFailure());

    expect((await ready()).title.value, isNull);
  });

  for (final status in <PositionStatus>[
    PositionStatus.open,
    PositionStatus.closed,
  ]) {
    test('a ${status.name} position shows on the position page', () async {
      trading.onPosition = (_) =>
          Ok<PracticePosition?>(position(status: status));
      await ready();

      expect(navigation.calls, <NavigationCall>[
        (method: 'backTo', route: Routes.positionOf(ticker), arguments: null),
        (method: 'offNamed', route: Routes.positionOf(ticker), arguments: null),
      ]);
    });
  }

  test('the position page open below is gone back to', () async {
    trading.onPosition = (_) => Ok<PracticePosition?>(position());
    navigation.openRoutes.add(Routes.positionOf(ticker));
    await ready();

    expect(navigation.calls.single.method, 'backTo');
  });

  test('no position: empty, and View market leads to the market', () async {
    trading.onPosition = (_) => const Ok<PracticePosition?>(null);
    final viewModel = await ready();

    expect(viewModel.state.value, isA<ViewEmpty<PracticePosition>>());
    viewModel.openMarket();
    expect(navigation.calls.last, (
      method: 'offNamed',
      route: Routes.marketDetailOf(ticker),
      arguments: null,
    ));
  });

  test('a failed load shows the error, and Retry loads', () async {
    trading.onPosition = (_) => const Err<PracticePosition?>(NetworkFailure());
    final viewModel = await ready();
    expect(viewModel.state.value, isA<ViewFailure<PracticePosition>>());

    trading.onPosition = (_) => Ok<PracticePosition?>(settled());
    await viewModel.load();
    expect(viewModel.state.value, isA<ViewData<PracticePosition>>());
  });

  test('an answer after a newer one, or after close, is dropped', () async {
    trading.holdPosition = true;
    final viewModel = make()..onReady();
    await pumpEventQueue();
    final retry = viewModel.load();
    await pumpEventQueue();
    trading.heldPositions[1].complete(
      Ok<PracticePosition?>(settled(side: MarketSide.no)),
    );
    await retry;
    trading.heldPositions[0].complete(Ok<PracticePosition?>(settled()));
    await pumpEventQueue();
    final shown = viewModel.state.value as ViewData<PracticePosition>;
    expect(shown.data.side, MarketSide.no);

    final closing = viewModel.load();
    await pumpEventQueue();
    viewModel.onClose();
    trading.heldPositions[2].complete(
      const Err<PracticePosition?>(NetworkFailure()),
    );
    await closing;
    expect(viewModel.state.value, isA<ViewLoading<PracticePosition>>());
  });

  test('onReady after the page closed starts nothing', () async {
    make()
      ..onClose()
      ..onReady();
    await pumpEventQueue();

    expect(trading.positionCalls, isEmpty);
    expect(markets.detailCalls, isEmpty);
  });

  test('a title after the page closed is dropped', () async {
    markets.holdDetail = true;
    final viewModel = make()..onReady();
    await pumpEventQueue();
    viewModel.onClose();
    markets.heldDetails.single.complete(Ok<MarketDetail>(detail()));
    await pumpEventQueue();

    expect(viewModel.title.value, isNull);
  });

  test('Done goes back', () {
    make().done();

    expect(navigation.calls.single.method, 'back');
  });
}

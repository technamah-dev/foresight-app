import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/app/widgets/app_navigation_bar.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/services/analytics_service.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/market_page.dart';
import 'package:foresight/data/models/market_query.dart';
import 'package:foresight/data/models/market_tick.dart';
import 'package:foresight/data/models/price.dart';
import 'package:foresight/data/realtime/realtime_service.dart';
import 'package:foresight/domain/discover.dart';
import 'package:foresight/modules/home/home_view_model.dart';

import '../../helpers/fake_market_repository.dart';
import '../../helpers/fake_navigation_service.dart';
import '../../helpers/fake_realtime_service.dart';
import '../../helpers/fake_session_service.dart';
import '../../helpers/recording_analytics_service.dart';

MarketSummary market(
  String ticker, {
  int volume = 1,
  MarketStatus status = MarketStatus.open,
}) => MarketSummary(
  ticker: ticker,
  eventTicker: 'SAMPLE',
  seriesTicker: 'SAMPLE',
  title: 'Sample market $ticker',
  category: 'economy',
  status: status,
  volume24h: Quantity.whole(volume),
  lastPrice: Price(4000),
);

Result<MarketPage> page(List<MarketSummary> markets) =>
    Ok<MarketPage>(MarketPage(markets: markets));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeMarketRepository markets;
  late FakeConfigRepository config;
  late FakeRealtimeService realtime;
  late FakeNavigationService navigation;
  late RecordingAnalyticsService analytics;

  final eight = <MarketSummary>[
    for (var i = 1; i <= 8; i++) market('M$i', volume: i),
  ];

  HomeViewModel make({bool isPro = false}) => HomeViewModel(
    markets: markets,
    config: config,
    session: FakeSessionService(isPro: isPro),
    realtime: realtime,
    navigation: navigation,
    analytics: analytics,
  );

  Discover shown(HomeViewModel viewModel) =>
      (viewModel.state.value as ViewData<Discover>).data;

  setUp(() {
    markets = FakeMarketRepository(onList: (_) => page(eight));
    config = FakeConfigRepository(attributionText: 'Sample attribution.');
    realtime = FakeRealtimeService(status: RealtimeStatus.live);
    navigation = FakeNavigationService();
    analytics = RecordingAnalyticsService();
  });

  test('starts loading, then ranks the open markets', () async {
    final viewModel = make();
    expect(viewModel.state.value, isA<ViewLoading<Discover>>());

    viewModel.onReady();
    await pumpEventQueue();

    expect(markets.listCalls.single.query, MarketQuery());
    expect(markets.listCalls.single.refresh, isFalse);
    final discover = shown(viewModel);
    expect(discover.featured!.ticker, 'M8');
    expect(discover.tickers, <String>['M8', 'M7', 'M6', 'M5', 'M4', 'M3']);
    expect(viewModel.stale.value, isFalse);
    expect(viewModel.attribution.value, 'Sample attribution.');
    expect(config.loads, 1);
    viewModel.onClose();
  });

  test('no open market is the empty state', () async {
    markets.onList = (_) =>
        page(<MarketSummary>[market('C1', status: MarketStatus.closed)]);
    final viewModel = make()..onReady();
    await pumpEventQueue();

    expect(viewModel.state.value, isA<ViewEmpty<Discover>>());
    viewModel.onClose();
  });

  test('a failed first load shows the error, and Retry loads again', () async {
    markets.onList = (_) => const Err<MarketPage>(NetworkFailure());
    final viewModel = make()..onReady();
    await pumpEventQueue();

    expect(
      viewModel.state.value,
      isA<ViewFailure<Discover>>().having(
        (state) => state.failure,
        'failure',
        isA<NetworkFailure>(),
      ),
    );

    markets.onList = (_) => page(eight);
    final retry = viewModel.load();
    expect(viewModel.state.value, isA<ViewLoading<Discover>>());
    await retry;
    expect(shown(viewModel).featured!.ticker, 'M8');
    viewModel.onClose();
  });

  test('a failed refresh keeps the markets and marks them stale', () async {
    final viewModel = make()..onReady();
    await pumpEventQueue();
    final before = shown(viewModel);

    markets.onList = (_) => const Err<MarketPage>(ServerFailure());
    final refresh = viewModel.load(refresh: true);
    expect(viewModel.state.value, isA<ViewData<Discover>>());
    await refresh;

    expect(markets.listCalls.last.refresh, isTrue);
    expect(shown(viewModel), same(before));
    expect(viewModel.stale.value, isTrue);

    markets.onList = (_) => page(eight.take(3).toList());
    await viewModel.load(refresh: true);
    expect(viewModel.stale.value, isFalse);
    expect(shown(viewModel).tickers, <String>['M3', 'M2', 'M1']);
    viewModel.onClose();
  });

  test('a late answer never replaces a newer one', () async {
    markets.hold = true;
    final viewModel = make()..onReady();
    await pumpEventQueue();
    final second = viewModel.load(refresh: true);
    await pumpEventQueue();
    expect(markets.held, hasLength(2));

    markets.held[1].$2.complete(page(<MarketSummary>[market('NEW')]));
    await second;
    markets.held[0].$2.complete(page(eight));
    await pumpEventQueue();

    expect(shown(viewModel).featured!.ticker, 'NEW');
    viewModel.onClose();
  });

  test(
    'keeps the shown markets live and applies their ticks in place',
    () async {
      final viewModel = make()..onReady();
      await pumpEventQueue();
      expect(realtime.listening, shown(viewModel).tickers.toSet());

      realtime.emit(MarketTick(ticker: 'M5', lastPrice: Price(7300)));
      await pumpEventQueue();

      final discover = shown(viewModel);
      expect(discover.trending[2].ticker, 'M5');
      expect(discover.trending[2].chance, Price(7300));
      expect(discover.tickers, <String>['M8', 'M7', 'M6', 'M5', 'M4', 'M3']);

      markets.onList = (_) => page(eight.take(2).toList());
      await viewModel.load(refresh: true);
      expect(realtime.listening, <String>{'M2', 'M1'});

      viewModel.onClose();
      await pumpEventQueue();
      expect(realtime.listening, isEmpty);
    },
  );

  test(
    'covered by another page: listens to nothing, then refreshes once',
    () async {
      final viewModel = make()..onReady();
      addTearDown(viewModel.onClose);
      await pumpEventQueue();
      final tickers = shown(viewModel).tickers.toSet();
      final reads = markets.listCalls.length;

      viewModel.pauseUpdates();
      expect(realtime.listening, isEmpty);

      viewModel.resumeUpdates();
      await pumpEventQueue();
      expect(realtime.listening, tickers);
      expect(markets.listCalls, hasLength(reads + 1));
      expect(markets.listCalls.last.refresh, isTrue);
    },
  );

  test('a tick with nothing on screen changes nothing', () async {
    markets.onList = (_) => const Err<MarketPage>(NetworkFailure());
    final viewModel = make()..onReady();
    await pumpEventQueue();

    realtime.emit(const MarketTick(ticker: 'M1'));
    await pumpEventQueue();
    expect(viewModel.state.value, isA<ViewFailure<Discover>>());
    viewModel.onClose();
  });

  group('while the socket is not live', () {
    setUp(() => realtime = FakeRealtimeService());

    test('refreshes quietly every 15 seconds, until it is live', () {
      fakeAsync((async) {
        final viewModel = make()..onReady();
        async.flushMicrotasks();
        expect(markets.listCalls, hasLength(1));

        markets.hold = true;
        async.elapse(const Duration(seconds: 15));
        expect(markets.listCalls, hasLength(2));
        expect(markets.listCalls.last.refresh, isTrue);
        expect(viewModel.state.value, isA<ViewData<Discover>>());

        markets
          ..onList = ((_) => const Err<MarketPage>(NetworkFailure()))
          ..release();
        async.flushMicrotasks();
        expect(viewModel.state.value, isA<ViewData<Discover>>());
        expect(viewModel.stale.value, isTrue);

        markets.hold = false;
        realtime.setStatus(RealtimeStatus.live);
        async.elapse(const Duration(minutes: 1));
        expect(markets.listCalls, hasLength(2));
        viewModel.onClose();
      });
    });

    test('an empty Home keeps checking, and stays empty on failure', () {
      fakeAsync((async) {
        markets.onList = (_) => page(const <MarketSummary>[]);
        final viewModel = make()..onReady();
        async.flushMicrotasks();
        expect(viewModel.state.value, isA<ViewEmpty<Discover>>());

        markets.onList = (_) => const Err<MarketPage>(NetworkFailure());
        async.elapse(const Duration(seconds: 15));
        expect(markets.listCalls, hasLength(2));
        expect(viewModel.state.value, isA<ViewEmpty<Discover>>());
        expect(viewModel.stale.value, isFalse);

        markets.onList = (_) => page(eight);
        async.elapse(const Duration(seconds: 15));
        expect(viewModel.state.value, isA<ViewData<Discover>>());
        viewModel.onClose();
      });
    });

    test('nothing polls before a first load succeeds', () {
      fakeAsync((async) {
        markets.onList = (_) => const Err<MarketPage>(NetworkFailure());
        final viewModel = make()..onReady();
        async
          ..flushMicrotasks()
          ..elapse(const Duration(minutes: 1));

        expect(markets.listCalls, hasLength(1));
        viewModel.onClose();
      });
    });

    test('closing stops the polling and drops a late answer', () {
      fakeAsync((async) {
        final viewModel = make()..onReady();
        async.flushMicrotasks();
        markets.hold = true;
        async.elapse(const Duration(seconds: 15));
        expect(markets.held, hasLength(1));

        viewModel.onClose();
        markets
          ..onList = ((_) => page(<MarketSummary>[market('LATE')]))
          ..release();
        async
          ..flushMicrotasks()
          ..elapse(const Duration(minutes: 1));

        expect(shown(viewModel).featured!.ticker, 'M8');
        expect(markets.listCalls, hasLength(2));
      });
    });
  });

  test('without a config, there is no attribution', () async {
    config = FakeConfigRepository(failure: const NetworkFailure());
    final viewModel = make()..onReady();
    await pumpEventQueue();

    expect(viewModel.attribution.value, isNull);
    expect(viewModel.state.value, isA<ViewData<Discover>>());
    viewModel.onClose();
  });

  test('the Pro banner is for users without Pro', () {
    expect(make().showProBanner, isTrue);
    expect(make(isPro: true).showProBanner, isFalse);
  });

  test('opens a market, a category, Pro and the other tabs', () async {
    final viewModel = make()
      ..openMarket(market('SAMPLE-IDX-27JAN13'))
      ..openCategory(MarketCategory.crypto)
      ..openCategory(null)
      ..openPro()
      ..selectTab(AppTab.markets)
      ..selectTab(AppTab.profile);

    expect(navigation.calls, <NavigationCall>[
      (
        method: 'toNamed',
        route: '/markets/SAMPLE-IDX-27JAN13',
        arguments: null,
      ),
      (
        method: 'offAllNamed',
        route: Routes.markets,
        arguments: MarketCategory.crypto,
      ),
      (method: 'offAllNamed', route: Routes.markets, arguments: null),
      (method: 'toNamed', route: Routes.pro, arguments: null),
      (method: 'offAllNamed', route: Routes.markets, arguments: null),
      (method: 'offAllNamed', route: Routes.profile, arguments: null),
    ]);
    expect(
      analytics.events.whereType<MarketsFiltered>().map(
        (event) => event.category,
      ),
      <String>['crypto', 'all'],
    );
    viewModel.onClose();
  });
}

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/errors/app_exception.dart';
import 'package:foresight/core/network/api_client.dart';
import 'package:foresight/data/datasources/mock/fixture_loader.dart';
import 'package:foresight/data/datasources/mock/mock_api_interceptor.dart';
import 'package:foresight/data/datasources/mock/mock_market_prices.dart';
import 'package:foresight/data/datasources/mock/mock_practice_state.dart';
import 'package:foresight/data/datasources/mock/mock_routes.dart';
import 'package:foresight/data/datasources/remote/alerts_remote_data_source.dart';
import 'package:foresight/data/datasources/remote/limits_remote_data_source.dart';
import 'package:foresight/data/datasources/remote/markets_remote_data_source.dart';
import 'package:foresight/data/datasources/remote/practice_remote_data_source.dart';
import 'package:foresight/data/models/alert.dart';
import 'package:foresight/data/models/candle.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/market_query.dart';
import 'package:foresight/data/models/points.dart';
import 'package:foresight/data/models/practice.dart';
import 'package:foresight/data/models/price.dart';

import '../../../helpers/disk_asset_bundle.dart';

const _cpi = 'SAMPLE-CPI-27JAN';
const _btc = 'SAMPLE-BTC-27JAN-100K';
const _gdp = 'SAMPLE-GDP-26Q3';
const _keyA = '123e4567-e89b-42d3-a456-426614174000';
const _keyB = '123e4567-e89b-42d3-a456-426614174001';
const _keyC = '123e4567-e89b-42d3-a456-426614174002';
final _now = DateTime.utc(2026, 12, 17, 10, 30);

/// The Sprint 21 mock API end to end, through the app's real API client and
/// data sources, so every answer parses as the app's models.
void main() {
  late MockMarketPrices prices;
  late MockPracticeState practice;
  late PracticeRemoteDataSource trading;
  late MarketsRemoteDataSource markets;
  late AlertsRemoteDataSource alerts;
  late LimitsRemoteDataSource limits;

  setUp(() {
    final fixtures = FixtureLoader(bundle: DiskAssetBundle());
    prices = MockMarketPrices(fixtures, now: () => _now);
    practice = MockPracticeState(
      fixtures: fixtures,
      prices: prices,
      now: () => _now,
    );
    final dio = Dio(BaseOptions(baseUrl: 'https://api.invalid/v1'))
      ..interceptors.add(
        MockApiInterceptor(
          fixtures: fixtures,
          routes: MockRoutes.build(prices: prices, practice: practice),
          delay: (_) async {},
        ),
      );
    final api = DioApiClient(dio);
    trading = PracticeRemoteDataSource(api);
    markets = MarketsRemoteDataSource(api);
    alerts = AlertsRemoteDataSource(api);
    limits = LimitsRemoteDataSource(api);
  });

  OrderRequest order(String ticker, MarketSide side, int points) =>
      OrderRequest(ticker: ticker, side: side, amount: Points.whole(points));

  group('markets', () {
    test('list, detail, book and history agree on the live price', () async {
      prices.record(_btc, 61);

      final page = await markets.list(MarketQuery());
      final listed = page.markets.firstWhere((m) => m.ticker == _btc);
      expect(listed.lastPrice, Price(6100));
      expect(listed.yesAsk, Price(6200));

      final detail = await markets.detail(_btc);
      expect(detail.market.yesBid, Price(6000));
      expect(detail.market.noAsk, Price(4000));

      final book = await markets.orderbook(_btc);
      expect(book.impliedYesAsk, Price(6200));
      expect(book.impliedNoAsk, Price(4000));
      expect(book.yesBids.first.price, Price(6000));

      final history = await markets.candles(_btc, CandleRange.day);
      expect(history.candles, hasLength(24));
      expect(history.candles.last.priceClose, Price(6100));
    });

    test('each market has its own history and book', () async {
      final cpi = await markets.candles(_cpi, CandleRange.week);
      final btc = await markets.candles(_btc, CandleRange.week);
      expect(cpi.candles.last.priceClose, Price(4200));
      expect(btc.candles.last.priceClose, Price(2800));
      expect(cpi.periodMinutes, 240);
      expect(
        (await markets.orderbook(_btc)).impliedYesAsk,
        isNot((await markets.orderbook(_cpi)).impliedYesAsk),
      );
    });

    test('an unknown market is not found', () async {
      await expectLater(
        markets.orderbook('SAMPLE-NOPE'),
        throwsA(isA<NotFoundException>()),
      );
      await expectLater(
        markets.candles('SAMPLE-NOPE', CandleRange.day),
        throwsA(isA<NotFoundException>()),
      );
    });
  });

  group('practice trading', () {
    test('an order fills at the ask and the portfolio follows', () async {
      final before = await trading.portfolio();
      expect(before.balance, Points.parse('9979.60', 'b'));

      // BTC Yes asks 29 cents: 50 points buy 172 contracts for 49.88.
      final fill = await trading.placeOrder(
        order(_btc, MarketSide.yes, 50),
        idempotencyKey: _keyA,
      );
      expect(fill.contracts, 172);
      expect(fill.averagePrice, Price(2900));
      expect(fill.cost, Points.parse('49.88', 'c'));
      expect(fill.maxPayout, Points.whole(172));
      expect(fill.filledAt, _now);

      final after = await trading.portfolio();
      expect(after.balance, Points.parse('9929.72', 'b'));
      final held = after.positions.firstWhere((p) => p.ticker == _btc);
      expect(held.status, PositionStatus.open);
      expect(held.contracts, 172);
      expect(held.currentPrice, Price(2700));
      expect(held.marketValue, Points.parse('46.44', 'v'));
      expect(held.unrealizedPnl, Points.parse('-3.44', 'u'));
      // The fixture's CPI position is still there, and the settled sample.
      expect(after.positions.map((p) => p.ticker), contains(_cpi));
      expect(
        after.positions.firstWhere((p) => p.ticker == _gdp).status,
        PositionStatus.settled,
      );
      expect(
        after.openPositionsValue,
        Points.parse('46.44', 'v') + Points.parse('41.00', 'v'),
      );

      final activity = await trading.activity();
      expect(activity.items.first.type, ActivityType.buy);
      expect(activity.items.first.amount, Points.parse('-49.88', 'a'));
      expect(activity.hasMore, isFalse);
    });

    test('the value follows the live price', () async {
      await trading.placeOrder(
        order(_btc, MarketSide.yes, 29),
        idempotencyKey: _keyA,
      );
      prices.record(_btc, 40);
      final held = await trading.position(_btc);
      expect(held.contracts, 100);
      expect(held.currentPrice, Price(3900));
      expect(held.unrealizedPnl, Points.whole(10));
    });

    test('a second buy adds to the position', () async {
      await trading.placeOrder(
        order(_cpi, MarketSide.yes, 43),
        idempotencyKey: _keyA,
      );
      final held = await trading.position(_cpi);
      expect(held.contracts, 200);
      expect(held.cost, Points.whole(85));
      expect(held.averagePrice, Price(4250));
    });

    test('the same key returns the same fill without trading twice', () async {
      final first = await trading.placeOrder(
        order(_btc, MarketSide.no, 20),
        idempotencyKey: _keyA,
      );
      final again = await trading.placeOrder(
        order(_btc, MarketSide.no, 20),
        idempotencyKey: _keyA,
      );
      expect(again.orderId, first.orderId);
      expect((await trading.position(_btc)).contracts, first.contracts);
    });

    test('closing sells at the bid and credits the balance', () async {
      final closed = await trading.closePosition(_cpi, idempotencyKey: _keyA);
      expect(closed.contracts, 100);
      expect(closed.exitPrice, Price(4100));
      expect(closed.proceeds, Points.whole(41));
      expect(closed.realizedPnl, Points.whole(-1));

      final after = await trading.portfolio();
      expect(after.balance, Points.parse('10020.60', 'b'));
      expect(after.positions.map((p) => p.ticker), isNot(contains(_cpi)));
      await expectLater(
        trading.position(_cpi),
        throwsA(isA<NotFoundException>()),
      );
      expect(
        (await trading.closePosition(_cpi, idempotencyKey: _keyA)).proceeds,
        closed.proceeds,
      );
      await expectLater(
        trading.closePosition(_cpi, idempotencyKey: _keyB),
        throwsA(isA<NotFoundException>()),
      );
    });

    test('buying the other side sells the held one first', () async {
      // CPI No asks 59 cents; the 100 Yes sell at 41 cents first.
      final fill = await trading.placeOrder(
        order(_cpi, MarketSide.no, 59),
        idempotencyKey: _keyA,
      );
      expect(fill.contracts, 100);
      final held = await trading.position(_cpi);
      expect(held.side, MarketSide.no);
      expect(held.contracts, 100);
      final items = (await trading.activity()).items;
      expect(items[0].type, ActivityType.buy);
      expect(items[1].type, ActivityType.sell);
      expect(items[1].side, MarketSide.yes);
      expect((await trading.portfolio()).balance, Points.parse('9961.60', 'b'));
    });

    test('refuses what the backend would refuse', () async {
      await expectLater(
        trading.placeOrder(
          order(_btc, MarketSide.yes, 20000),
          idempotencyKey: _keyA,
        ),
        throwsA(
          isA<TradeRejectedException>().having(
            (e) => e.reason,
            'reason',
            TradeRejection.insufficientBalance,
          ),
        ),
      );
      await expectLater(
        trading.placeOrder(
          order(_gdp, MarketSide.yes, 10),
          idempotencyKey: _keyB,
        ),
        throwsA(
          isA<TradeRejectedException>().having(
            (e) => e.reason,
            'reason',
            TradeRejection.marketClosed,
          ),
        ),
      );
      await expectLater(
        trading.placeOrder(
          OrderRequest(
            ticker: _btc,
            side: MarketSide.yes,
            amount: Points.parse('0.10', 'a'),
          ),
          idempotencyKey: _keyC,
        ),
        throwsA(isA<ValidationException>()),
      );
      expect((await trading.portfolio()).balance, Points.parse('9979.60', 'b'));
    });

    test('a reset starts again from the fixtures', () async {
      await trading.closePosition(_cpi, idempotencyKey: _keyA);
      practice.reset();
      final again = await trading.portfolio();
      expect(again.balance, Points.parse('9979.60', 'b'));
      expect(again.positions.map((p) => p.ticker), contains(_cpi));
      expect(
        (await trading.closePosition(_cpi, idempotencyKey: _keyA)).proceeds,
        Points.whole(41),
      );
    });
  });

  group('alerts and limits', () {
    test('a created alert is listed until it is deleted', () async {
      final before = await alerts.alerts();
      final created = await alerts.create(
        NewAlert(
          ticker: _cpi,
          type: AlertType.priceAbove,
          threshold: Price(5000),
        ),
      );
      expect(created.threshold, Price(5000));
      expect(created.createdAt, _now);
      final listed = await alerts.alerts();
      expect(listed, hasLength(before.length + 1));
      expect(listed.last.id, created.id);

      await alerts.delete(created.id);
      expect(
        (await alerts.alerts()).map((a) => a.id),
        isNot(contains(created.id)),
      );
      // Gone already: the app counts that as deleted.
      await alerts.delete(created.id);
      expect(await alerts.alerts(), hasLength(before.length));
    });

    test('the session reminder reads back as set', () async {
      expect((await limits.limits()).sessionReminderMinutes, isNull);
      await limits.setReminder(30);
      expect((await limits.limits()).sessionReminderMinutes, 30);
      await limits.setReminder(null);
      expect((await limits.limits()).sessionReminderMinutes, isNull);
    });
  });
}

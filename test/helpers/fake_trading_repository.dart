import 'dart:async';

import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/points.dart';
import 'package:foresight/data/models/practice.dart';
import 'package:foresight/data/models/price.dart';
import 'package:foresight/data/repositories/trading_repository.dart';

typedef OrderCall = ({OrderRequest request, String idempotencyKey});

/// A sample fill for [request]: whole contracts at 0.43, no fee.
OrderFill sampleFill(OrderRequest request) {
  final estimate = OrderEstimate.of(request.amount, Price(4300));
  return OrderFill(
    orderId: 'ord_sample',
    ticker: request.ticker,
    side: request.side,
    contracts: estimate.contracts,
    averagePrice: Price(4300),
    cost: estimate.cost,
    fee: Points.zero,
    maxPayout: estimate.maxPayout,
    maxLoss: estimate.cost,
    filledAt: DateTime.utc(2026, 12, 12, 9),
  );
}

/// A portfolio with [balance] and no positions.
Portfolio samplePortfolio({
  Points? balance,
  List<PracticePosition> positions = const <PracticePosition>[],
  ForecastScore score = const ForecastScore(resolvedCount: 0),
}) => Portfolio(
  balance: balance ?? Points.whole(10000),
  openPositionsValue: Points.zero,
  forecastScore: score,
  positions: positions,
);

/// An open position in [ticker].
PracticePosition samplePosition({
  String ticker = 'SAMPLE-CPI-27JAN',
  MarketSide side = MarketSide.yes,
  PositionStatus status = PositionStatus.open,
  MarketSide? result,
}) {
  final open = status == PositionStatus.open;
  final settled = status == PositionStatus.settled;
  final won = result == side;
  return PracticePosition(
    ticker: ticker,
    side: side,
    contracts: 100,
    averagePrice: Price(4200),
    cost: Points.whole(42),
    maxPayout: Points.whole(100),
    status: status,
    openedAt: DateTime.utc(2026, 12, 9, 15, 20),
    currentPrice: open ? Price(4300) : null,
    marketValue: open ? Points.whole(43) : null,
    unrealizedPnl: open ? Points.whole(1) : null,
    realizedPnl: open
        ? null
        : settled
        ? (won ? Points.whole(58) : Points.whole(-42))
        : Points.whole(1),
    result: settled ? result : null,
    payout: settled ? (won ? Points.whole(100) : Points.zero) : null,
  );
}

/// A [TradingRepository] for view model tests. Every call is recorded and
/// answered by its `on…` function; with a `hold…` flag on, calls wait until
/// the test completes them, to check what happens to late answers.
class FakeTradingRepository implements TradingRepository {
  Result<OrderFill> Function(OrderCall call) onOrder = (call) =>
      Ok<OrderFill>(sampleFill(call.request));
  final List<OrderCall> orderCalls = <OrderCall>[];
  bool holdOrder = false;
  final List<Completer<Result<OrderFill>>> heldOrders =
      <Completer<Result<OrderFill>>>[];

  Result<Portfolio> Function() onPortfolio = () =>
      Ok<Portfolio>(samplePortfolio());
  int portfolioCalls = 0;
  bool holdPortfolio = false;
  final List<Completer<Result<Portfolio>>> heldPortfolios =
      <Completer<Result<Portfolio>>>[];

  Result<PracticePosition?> Function(String ticker) onPosition = (ticker) =>
      Ok<PracticePosition?>(samplePosition(ticker: ticker));
  final List<String> positionCalls = <String>[];
  bool holdPosition = false;
  final List<Completer<Result<PracticePosition?>>> heldPositions =
      <Completer<Result<PracticePosition?>>>[];

  Result<ClosedPosition> Function(String ticker) onClose = (ticker) =>
      Ok<ClosedPosition>(
        ClosedPosition(
          ticker: ticker,
          side: MarketSide.yes,
          contracts: 100,
          exitPrice: Price(4300),
          proceeds: Points.whole(43),
          realizedPnl: Points.whole(1),
          fee: Points.zero,
          closedAt: DateTime.utc(2026, 12, 11, 10, 5),
        ),
      );
  final List<({String ticker, String idempotencyKey})> closeCalls =
      <({String ticker, String idempotencyKey})>[];
  bool holdClose = false;
  final List<Completer<Result<ClosedPosition>>> heldCloses =
      <Completer<Result<ClosedPosition>>>[];

  Result<ActivityPage> Function(String? cursor) onActivity = (_) =>
      const Ok<ActivityPage>(ActivityPage(items: <ActivityItem>[]));
  final List<String?> activityCalls = <String?>[];
  bool holdActivity = false;
  final List<Completer<Result<ActivityPage>>> heldActivity =
      <Completer<Result<ActivityPage>>>[];

  static Future<Result<T>> _answer<T>(
    bool hold,
    List<Completer<Result<T>>> held,
    Result<T> Function() answer,
  ) {
    if (!hold) return Future<Result<T>>.value(answer());
    final completer = Completer<Result<T>>();
    held.add(completer);
    return completer.future;
  }

  @override
  Future<Result<OrderFill>> placeOrder(
    OrderRequest request, {
    required String idempotencyKey,
  }) {
    final call = (request: request, idempotencyKey: idempotencyKey);
    orderCalls.add(call);
    return _answer(holdOrder, heldOrders, () => onOrder(call));
  }

  @override
  Future<Result<Portfolio>> portfolio() {
    portfolioCalls++;
    return _answer(holdPortfolio, heldPortfolios, onPortfolio);
  }

  @override
  Future<Result<PracticePosition?>> position(String ticker) {
    positionCalls.add(ticker);
    return _answer(holdPosition, heldPositions, () => onPosition(ticker));
  }

  @override
  Future<Result<ClosedPosition>> closePosition(
    String ticker, {
    required String idempotencyKey,
  }) {
    closeCalls.add((ticker: ticker, idempotencyKey: idempotencyKey));
    return _answer(holdClose, heldCloses, () => onClose(ticker));
  }

  @override
  Future<Result<ActivityPage>> activity({String? cursor}) {
    activityCalls.add(cursor);
    return _answer(holdActivity, heldActivity, () => onActivity(cursor));
  }
}

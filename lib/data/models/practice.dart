/// The practice trading API (Sprint 4 spec §3). Points have no cash value.
/// The server decides every fill, balance and settlement; these models only
/// read what it returns. Parsing is strict: a missing field, a wrong type or
/// an unknown value is a [FormatException] that names the field, never the
/// value.
library;

import 'package:foresight/core/utils/validators.dart';
import 'package:foresight/data/models/json_reader.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/points.dart';
import 'package:foresight/data/models/price.dart';

String _ticker(JsonReader reader) {
  final ticker = reader.required<String>('ticker');
  if (!Validators.isMarketTicker(ticker)) {
    throw const FormatException('ticker is not a market ticker');
  }
  return ticker;
}

Points _points(JsonReader reader, String key) =>
    Points.fromJson(reader[key], key) ??
    (throw FormatException('$key is missing'));

Price _price(JsonReader reader, String key) =>
    Price.fromJson(reader[key], key) ??
    (throw FormatException('$key is missing'));

int _contracts(JsonReader reader, {int min = 1}) {
  final contracts = reader.required<int>('contracts');
  if (contracts < min) throw const FormatException('contracts is too small');
  return contracts;
}

/// The body of `POST /practice/orders`: spend [amount] points on [side].
final class OrderRequest {
  const OrderRequest({
    required this.ticker,
    required this.side,
    required this.amount,
  });

  final String ticker;
  final MarketSide side;
  final Points amount;

  Map<String, Object?> toJson() => <String, Object?>{
    'ticker': ticker,
    'side': side.apiValue,
    'amount': amount.toJson(),
  };
}

/// What the trade sheet shows before an order: the whole contracts an amount
/// covers at an ask, what they cost and what they can pay. Only an estimate:
/// the server's fill decides.
final class OrderEstimate {
  const OrderEstimate._({
    required this.contracts,
    required this.cost,
    required this.maxPayout,
  });

  /// [amount] must not be negative, and at most [maxAmount].
  factory OrderEstimate.of(Points amount, Price ask) {
    final hundredths = RangeError.checkValueInInterval(
      amount.hundredths,
      0,
      maxAmount.hundredths,
      'amount',
    );
    final perContract = ask.tenThousandths;
    if (perContract == 0) {
      return const OrderEstimate._(
        contracts: 0,
        cost: Points.zero,
        maxPayout: Points.zero,
      );
    }
    // One hundredth of a point is 100 ten-thousandths.
    final contracts = hundredths * 100 ~/ perContract;
    // Rounded up to a hundredth, so the estimate never understates the cost;
    // it never exceeds the amount.
    final cost = (contracts * perContract + 99) ~/ 100;
    return OrderEstimate._(
      contracts: contracts,
      cost: Points(cost),
      maxPayout: Points.whole(contracts),
    );
  }

  /// Far above any practice balance, and small enough that the arithmetic
  /// stays inside 64 bits.
  static final Points maxAmount = Points.whole(1000000000000);

  final int contracts;
  final Points cost;

  /// Each contract pays one point if it resolves its way.
  final Points maxPayout;

  /// All of the cost, if it resolves the other way.
  Points get maxLoss => cost;

  /// Practice orders have no fee.
  Points get fee => Points.zero;
}

/// The answer to `POST /practice/orders` (201).
final class OrderFill {
  const OrderFill({
    required this.orderId,
    required this.ticker,
    required this.side,
    required this.contracts,
    required this.averagePrice,
    required this.cost,
    required this.fee,
    required this.maxPayout,
    required this.maxLoss,
    required this.filledAt,
  });

  factory OrderFill.fromJson(Object? json) {
    final reader = JsonReader.of(json, 'order');
    if (reader.required<String>('status') != 'filled') {
      throw const FormatException('status is not filled');
    }
    return OrderFill(
      orderId: reader.required<String>('orderId'),
      ticker: _ticker(reader),
      side: MarketSide.fromJson(reader['side'], 'side'),
      contracts: _contracts(reader),
      averagePrice: _price(reader, 'averagePrice'),
      cost: _points(reader, 'cost'),
      fee: _points(reader, 'fee'),
      maxPayout: _points(reader, 'maxPayout'),
      maxLoss: _points(reader, 'maxLoss'),
      filledAt: reader.requiredTimestamp('filledAt'),
    );
  }

  final String orderId;
  final String ticker;
  final MarketSide side;
  final int contracts;
  final Price averagePrice;
  final Points cost;
  final Points fee;
  final Points maxPayout;
  final Points maxLoss;

  /// UTC.
  final DateTime filledAt;
}

enum PositionStatus {
  open,
  closed,
  settled;

  static PositionStatus fromJson(Object? json) => values.firstWhere(
    (status) => status.name == json,
    orElse: () => throw const FormatException('status is not a status'),
  );
}

/// A practice position, from the portfolio or `GET /practice/positions/{t}`.
/// An open one carries the current price, value and unrealized P/L; a closed
/// or settled one carries the realized P/L; a settled one adds the result and
/// the payout.
final class PracticePosition {
  const PracticePosition({
    required this.ticker,
    required this.side,
    required this.contracts,
    required this.averagePrice,
    required this.cost,
    required this.maxPayout,
    required this.status,
    required this.openedAt,
    this.currentPrice,
    this.marketValue,
    this.unrealizedPnl,
    this.realizedPnl,
    this.result,
    this.payout,
  });

  factory PracticePosition.fromJson(Object? json) {
    final reader = JsonReader.of(json, 'position');
    final status = PositionStatus.fromJson(reader['status']);
    final open = status == PositionStatus.open;
    final settled = status == PositionStatus.settled;
    return PracticePosition(
      ticker: _ticker(reader),
      side: MarketSide.fromJson(reader['side'], 'side'),
      contracts: _contracts(reader),
      averagePrice: _price(reader, 'averagePrice'),
      cost: _points(reader, 'cost'),
      maxPayout: _points(reader, 'maxPayout'),
      status: status,
      openedAt: reader.requiredTimestamp('openedAt'),
      currentPrice: open ? _price(reader, 'currentPrice') : null,
      marketValue: open ? _points(reader, 'marketValue') : null,
      unrealizedPnl: open ? _points(reader, 'unrealizedPnl') : null,
      realizedPnl: open ? null : _points(reader, 'realizedPnl'),
      result: settled ? MarketSide.fromJson(reader['result'], 'result') : null,
      payout: settled ? _points(reader, 'payout') : null,
    );
  }

  final String ticker;
  final MarketSide side;
  final int contracts;
  final Price averagePrice;
  final Points cost;
  final Points maxPayout;
  final PositionStatus status;

  /// UTC.
  final DateTime openedAt;

  /// Open positions only.
  final Price? currentPrice;
  final Points? marketValue;
  final Points? unrealizedPnl;

  /// Closed and settled positions only.
  final Points? realizedPnl;

  /// Settled positions only: the side the market resolved to, and what the
  /// position paid.
  final MarketSide? result;
  final Points? payout;

  bool get isOpen => status == PositionStatus.open;
  bool get isSettled => status == PositionStatus.settled;

  /// Settled the position's way.
  bool get won => result == side;
}

/// The answer to `POST /practice/positions/{ticker}/close`: the whole
/// position sold early (S4-4).
final class ClosedPosition {
  const ClosedPosition({
    required this.ticker,
    required this.side,
    required this.contracts,
    required this.exitPrice,
    required this.proceeds,
    required this.realizedPnl,
    required this.fee,
    required this.closedAt,
  });

  factory ClosedPosition.fromJson(Object? json) {
    final reader = JsonReader.of(json, 'closed position');
    return ClosedPosition(
      ticker: _ticker(reader),
      side: MarketSide.fromJson(reader['side'], 'side'),
      contracts: _contracts(reader),
      exitPrice: _price(reader, 'exitPrice'),
      proceeds: _points(reader, 'proceeds'),
      realizedPnl: _points(reader, 'realizedPnl'),
      fee: _points(reader, 'fee'),
      closedAt: reader.requiredTimestamp('closedAt'),
    );
  }

  final String ticker;
  final MarketSide side;
  final int contracts;
  final Price exitPrice;
  final Points proceeds;
  final Points realizedPnl;
  final Points fee;

  /// UTC.
  final DateTime closedAt;
}

/// A Brier score, from 0 (perfect) to 1, held exactly as ten-thousandths:
/// 0.21 is 2100. Lower is better.
extension type const Brier._(int tenThousandths) implements Object {
  factory Brier.parse(String raw, String field) =>
      Brier._(Price.parse(raw, field).tenThousandths);

  /// Rounded half up to two decimal places, as the portfolio shows it.
  String get display {
    final hundredths = (tenThousandths + 50) ~/ 100;
    final fraction = (hundredths % 100).toString().padLeft(2, '0');
    return '${hundredths ~/ 100}.$fraction';
  }
}

/// How well the user's resolved forecasts did. The score shows from the first
/// resolved forecast (S4-3); before that [brier] is null.
final class ForecastScore {
  const ForecastScore({required this.resolvedCount, this.brier});

  factory ForecastScore.fromJson(Object? json) {
    final reader = JsonReader.of(json, 'forecastScore');
    final count = reader.required<int>('resolvedCount');
    if (count < 0) throw const FormatException('resolvedCount is negative');
    final brier = switch (reader['brier']) {
      null => null,
      final String raw => Brier.parse(raw, 'brier'),
      _ => throw const FormatException('brier has the wrong type'),
    };
    return ForecastScore(
      resolvedCount: count,
      brier: count == 0 ? null : brier,
    );
  }

  final int resolvedCount;
  final Brier? brier;

  bool get hasScore => brier != null;
}

/// `GET /practice/portfolio`.
final class Portfolio {
  const Portfolio({
    required this.balance,
    required this.openPositionsValue,
    required this.forecastScore,
    required this.positions,
  });

  factory Portfolio.fromJson(Object? json) {
    final reader = JsonReader.of(json, 'portfolio');
    // Anything but practice points would be a real-money balance.
    if (reader.required<String>('unit') != unit) {
      throw const FormatException('unit is not practice points');
    }
    return Portfolio(
      balance: _points(reader, 'balance'),
      openPositionsValue: _points(reader, 'openPositionsValue'),
      forecastScore: ForecastScore.fromJson(reader['forecastScore']),
      positions: switch (reader['positions']) {
        final List<Object?> list => List<PracticePosition>.unmodifiable(
          list.map(PracticePosition.fromJson),
        ),
        _ => throw const FormatException('positions is not a list'),
      },
    );
  }

  static const unit = 'practice_points';

  final Points balance;
  final Points openPositionsValue;
  final ForecastScore forecastScore;
  final List<PracticePosition> positions;

  Iterable<PracticePosition> get openPositions =>
      positions.where((position) => position.isOpen);

  Iterable<PracticePosition> get settledPositions =>
      positions.where((position) => position.isSettled);
}

enum ActivityType {
  buy,
  sell,
  payout,

  /// The starting points: no market.
  grant;

  static ActivityType fromJson(Object? json) => values.firstWhere(
    (type) => type.name == json,
    orElse: () => throw const FormatException('type is not an activity type'),
  );
}

/// One line of `GET /practice/activity`. [amount] is the change to the
/// balance: negative for a buy. A grant has no market fields.
final class ActivityItem {
  const ActivityItem({
    required this.id,
    required this.type,
    required this.amount,
    required this.occurredAt,
    this.ticker,
    this.side,
    this.contracts,
    this.price,
  });

  factory ActivityItem.fromJson(Object? json) {
    final reader = JsonReader.of(json, 'activity item');
    final type = ActivityType.fromJson(reader['type']);
    final trade = type != ActivityType.grant;
    return ActivityItem(
      id: reader.required<String>('id'),
      type: type,
      amount: _points(reader, 'amount'),
      occurredAt: reader.requiredTimestamp('occurredAt'),
      ticker: trade ? _ticker(reader) : null,
      side: trade ? MarketSide.fromJson(reader['side'], 'side') : null,
      contracts: trade ? _contracts(reader) : null,
      price: trade ? _price(reader, 'price') : null,
    );
  }

  final String id;
  final ActivityType type;
  final Points amount;

  /// UTC.
  final DateTime occurredAt;

  /// Null for a grant.
  final String? ticker;
  final MarketSide? side;
  final int? contracts;
  final Price? price;
}

/// One page of `GET /practice/activity`, newest first.
final class ActivityPage {
  const ActivityPage({required this.items, this.cursor});

  factory ActivityPage.fromJson(Object? json) {
    final reader = JsonReader.of(json, 'activity page');
    final cursor = reader.optional<String>('cursor');
    return ActivityPage(
      items: switch (reader['items']) {
        final List<Object?> list => List<ActivityItem>.unmodifiable(
          list.map(ActivityItem.fromJson),
        ),
        _ => throw const FormatException('items is not a list'),
      },
      cursor: cursor == null || cursor.isEmpty ? null : cursor,
    );
  }

  final List<ActivityItem> items;

  /// Opaque: pass it back for the next page.
  final String? cursor;

  bool get hasMore => cursor != null;
}

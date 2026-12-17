import 'dart:async';

import 'package:foresight/data/datasources/mock/fixture_loader.dart';
import 'package:foresight/data/datasources/mock/mock_market_prices.dart';
import 'package:foresight/data/datasources/mock/mock_rejection.dart';
import 'package:foresight/data/models/points.dart';
import 'package:foresight/data/models/price.dart';

/// What the dev flavour's mock API remembers about practice trading, alerts
/// and reminders while the app runs (Sprint 21 spec M2 to M4). It starts from
/// the fixtures and changes with what the user does; [reset] puts it back.
///
/// Answers keep the shapes of the Sprint 4 and 5 specs. Dev only, and
/// forgotten when the app stops.
final class MockPracticeState {
  MockPracticeState({
    required this._fixtures,
    required this._prices,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final FixtureLoader _fixtures;
  final MockMarketPrices _prices;
  final DateTime Function() _now;

  Future<_Book>? _book;

  /// Back to the fixtures, as a new account would start.
  void reset() => _book = null;

  Future<_Book> get _ready => _book ??= _load();

  Future<_Book> _load() async {
    Future<Map<String, Object?>> read(String path) async =>
        (await _fixtures.loadJson(path))! as Map<String, Object?>;
    final portfolio = await read('practice/portfolio.json');
    final activity = await read('practice/activity.json');
    final alerts = await read('alerts/list.json');
    final limits = await read('limits/limits.json');
    final book = _Book(
      balance: Points.fromJson(portfolio['balance'], 'balance')!.hundredths,
      forecastScore: portfolio['forecastScore'],
      reminder: limits['sessionReminderMinutes'],
      reminderOptions: limits['reminderOptions'],
    );
    final positions = (portfolio['positions']! as List<Object?>)
        .cast<Map<String, Object?>>();
    for (final position in positions) {
      if (position['status'] == 'open') {
        final ticker = position['ticker']! as String;
        book.open[ticker] = _Position(
          side: position['side']! as String,
          contracts: position['contracts']! as int,
          cost: Points.fromJson(position['cost'], 'cost')!.hundredths,
          openedAt: position['openedAt']! as String,
        );
      } else {
        book.finished.add(position);
      }
    }
    book.activity.addAll(
      (activity['items']! as List<Object?>).cast<Map<String, Object?>>(),
    );
    book.alerts.addAll(
      (alerts['items']! as List<Object?>).cast<Map<String, Object?>>(),
    );
    return book;
  }

  String _timestamp() => _now().toUtc().toIso8601String();

  /// `POST /practice/orders`: fills at the current implied ask.
  Future<Map<String, Object?>> placeOrder(Object? request, String? key) async {
    final book = await _ready;
    final replay = book.replies['order:$key'];
    if (key != null && replay != null) return replay;
    if (request is! Map<String, Object?>) {
      throw const MockRejection(400, 'invalid_order');
    }
    final ticker = request['ticker'];
    final side = request['side'];
    final rawAmount = request['amount'];
    if (ticker is! String ||
        (side != 'yes' && side != 'no') ||
        rawAmount is! String) {
      throw const MockRejection(400, 'invalid_order');
    }
    final Points amount;
    try {
      amount = Points.parse(rawAmount, 'amount');
    } on FormatException {
      throw const MockRejection(400, 'invalid_order');
    }
    final market = await _prices.detail(ticker);
    if (market == null) throw const MockRejection.notFound();
    if (market['status'] != 'open') {
      throw const MockRejection(409, 'market_closed');
    }
    final cents = await _prices.current(ticker) ?? 50;
    final ask = side == 'yes' ? cents + 1 : 101 - cents;
    // As OrderEstimate counts them: one contract costs [ask] hundredths.
    final contracts = amount.hundredths ~/ ask;
    if (contracts <= 0) throw const MockRejection(400, 'invalid_order');
    final cost = contracts * ask;
    final held = book.open[ticker];
    final swapping = held != null && held.side != side;
    final freed = swapping ? held.contracts * _bid(held.side, cents) : 0;
    if (cost > book.balance + freed) {
      throw const MockRejection(409, 'insufficient_balance');
    }
    final now = _timestamp();
    if (swapping) _sell(book, ticker, held, cents, now);
    final kept = book.open[ticker];
    book.open[ticker] = _Position(
      side: side! as String,
      contracts: (kept?.contracts ?? 0) + contracts,
      cost: (kept?.cost ?? 0) + cost,
      openedAt: kept?.openedAt ?? now,
    );
    book.balance -= cost;
    book.activity.insert(0, <String, Object?>{
      'id': 'act_mock_${book.nextId++}',
      'type': 'buy',
      'ticker': ticker,
      'side': side,
      'contracts': contracts,
      'price': MockMarketPrices.price(ask),
      'amount': Points(-cost).toJson(),
      'occurredAt': now,
    });
    final fill = <String, Object?>{
      'orderId': 'ord_mock_${book.nextId++}',
      'status': 'filled',
      'ticker': ticker,
      'side': side,
      'contracts': contracts,
      'averagePrice': MockMarketPrices.price(ask),
      'cost': Points(cost).toJson(),
      'fee': Points.zero.toJson(),
      'maxPayout': Points.whole(contracts).toJson(),
      'maxLoss': Points(cost).toJson(),
      'filledAt': now,
    };
    if (key != null) book.replies['order:$key'] = fill;
    return fill;
  }

  /// `GET /practice/portfolio`, open positions at the current bid.
  Future<Map<String, Object?>> portfolio() async {
    final book = await _ready;
    final open =
        <Map<String, Object?>>[
          for (final MapEntry(key: ticker, value: position)
              in book.open.entries)
            await _openJson(ticker, position),
        ]..sort(
          (a, b) =>
              (b['openedAt']! as String).compareTo(a['openedAt']! as String),
        );
    var value = 0;
    for (final position in open) {
      value += Points.fromJson(position['marketValue'], 'v')!.hundredths;
    }
    return <String, Object?>{
      'balance': Points(book.balance).toJson(),
      'unit': 'practice_points',
      'openPositionsValue': Points(value).toJson(),
      'forecastScore': book.forecastScore,
      'positions': <Map<String, Object?>>[...open, ...book.finished],
    };
  }

  /// `GET /practice/positions/<ticker>`: 404 when none is held.
  Future<Map<String, Object?>> position(String ticker) async {
    final book = await _ready;
    final open = book.open[ticker];
    if (open != null) return await _openJson(ticker, open);
    for (final position in book.finished) {
      if (position['ticker'] == ticker) return position;
    }
    throw const MockRejection.notFound();
  }

  /// `POST /practice/positions/<ticker>/close`: sells it all at the bid.
  Future<Map<String, Object?>> close(String ticker, String? key) async {
    final book = await _ready;
    final replay = book.replies['close:$key'];
    if (key != null && replay != null) return replay;
    final held = book.open[ticker];
    if (held == null) throw const MockRejection.notFound();
    final cents = await _prices.current(ticker) ?? 50;
    final closed = _sell(book, ticker, held, cents, _timestamp());
    if (key != null) book.replies['close:$key'] = closed;
    return closed;
  }

  /// `GET /practice/activity`: everything, newest first, on one page.
  Future<Map<String, Object?>> activity() async => <String, Object?>{
    'items': List<Map<String, Object?>>.of((await _ready).activity),
    'cursor': null,
  };

  /// `GET /alerts`.
  Future<Map<String, Object?>> alerts() async => <String, Object?>{
    'items': List<Map<String, Object?>>.of((await _ready).alerts),
  };

  /// `POST /alerts`: listed until it is deleted.
  Future<Map<String, Object?>> createAlert(Object? request) async {
    final book = await _ready;
    if (request is! Map<String, Object?> ||
        request['ticker'] is! String ||
        request['type'] is! String) {
      throw const MockRejection(400, 'invalid_alert');
    }
    final alert = <String, Object?>{
      'id': 'alr_mock_${book.nextId++}',
      'ticker': request['ticker'],
      'type': request['type'],
      'threshold': request['threshold'],
      'createdAt': _timestamp(),
    };
    book.alerts.add(alert);
    return alert;
  }

  /// `DELETE /alerts/<id>`: 404 when there is none.
  Future<void> deleteAlert(String id) async {
    final book = await _ready;
    final before = book.alerts.length;
    book.alerts.removeWhere((alert) => alert['id'] == id);
    if (book.alerts.length == before) throw const MockRejection.notFound();
  }

  /// `GET /limits`.
  Future<Map<String, Object?>> limits() async {
    final book = await _ready;
    return <String, Object?>{
      'sessionReminderMinutes': book.reminder,
      'reminderOptions': book.reminderOptions,
    };
  }

  /// `PUT /limits`: the reminder reads back as set.
  Future<Map<String, Object?>> setLimits(Object? request) async {
    final book = await _ready;
    final minutes = request is Map<String, Object?>
        ? request['sessionReminderMinutes']
        : null;
    final options = book.reminderOptions;
    if (minutes != null &&
        (options is! List<Object?> || !options.contains(minutes))) {
      throw const MockRejection(400, 'invalid_reminder');
    }
    book.reminder = minutes;
    return await limits();
  }

  /// The bid for [side] when Yes trades at [cents].
  static int _bid(String side, int cents) =>
      side == 'yes' ? cents - 1 : 99 - cents;

  Map<String, Object?> _sell(
    _Book book,
    String ticker,
    _Position held,
    int cents,
    String now,
  ) {
    final bid = _bid(held.side, cents);
    final proceeds = held.contracts * bid;
    book.open.remove(ticker);
    book.balance += proceeds;
    book.activity.insert(0, <String, Object?>{
      'id': 'act_mock_${book.nextId++}',
      'type': 'sell',
      'ticker': ticker,
      'side': held.side,
      'contracts': held.contracts,
      'price': MockMarketPrices.price(bid),
      'amount': Points(proceeds).toJson(),
      'occurredAt': now,
    });
    return <String, Object?>{
      'ticker': ticker,
      'side': held.side,
      'contracts': held.contracts,
      'exitPrice': MockMarketPrices.price(bid),
      'proceeds': Points(proceeds).toJson(),
      'realizedPnl': Points(proceeds - held.cost).toJson(),
      'fee': Points.zero.toJson(),
      'closedAt': now,
    };
  }

  Future<Map<String, Object?>> _openJson(
    String ticker,
    _Position position,
  ) async {
    final cents = await _prices.current(ticker) ?? 50;
    final bid = _bid(position.side, cents);
    final value = position.contracts * bid;
    // Rounded to the nearest ten-thousandth of a point per contract.
    final average = Price(
      (position.cost * 100 / position.contracts).round().clamp(0, 10000),
    );
    return <String, Object?>{
      'ticker': ticker,
      'side': position.side,
      'contracts': position.contracts,
      'averagePrice': average.toJson(),
      'currentPrice': MockMarketPrices.price(bid),
      'cost': Points(position.cost).toJson(),
      'marketValue': Points(value).toJson(),
      'unrealizedPnl': Points(value - position.cost).toJson(),
      'realizedPnl': null,
      'maxPayout': Points.whole(position.contracts).toJson(),
      'status': 'open',
      'result': null,
      'payout': null,
      'openedAt': position.openedAt,
    };
  }
}

final class _Book {
  _Book({
    required this.balance,
    required this.forecastScore,
    required this.reminder,
    required this.reminderOptions,
  });

  /// Hundredths of a point.
  int balance;
  final Object? forecastScore;
  Object? reminder;
  final Object? reminderOptions;
  final Map<String, _Position> open = <String, _Position>{};

  /// Closed and settled positions, as the fixture has them.
  final List<Map<String, Object?>> finished = <Map<String, Object?>>[];

  /// Newest first.
  final List<Map<String, Object?>> activity = <Map<String, Object?>>[];
  final List<Map<String, Object?>> alerts = <Map<String, Object?>>[];

  /// Answers by idempotency key, so a retried request doesn't trade twice.
  final Map<String, Map<String, Object?>> replies =
      <String, Map<String, Object?>>{};
  int nextId = 1;
}

final class _Position {
  const _Position({
    required this.side,
    required this.contracts,
    required this.cost,
    required this.openedAt,
  });

  final String side;
  final int contracts;

  /// Hundredths of a point.
  final int cost;
  final String openedAt;
}

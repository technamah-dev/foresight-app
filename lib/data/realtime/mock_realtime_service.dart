import 'dart:async';
import 'dart:math';

import 'package:foresight/core/utils/foreground_timer.dart';
import 'package:foresight/core/utils/validators.dart';
import 'package:foresight/data/datasources/mock/fixture_loader.dart';
import 'package:foresight/data/datasources/mock/mock_market_prices.dart';
import 'package:foresight/data/datasources/mock/mock_routes.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/market_tick.dart';
import 'package:foresight/data/models/price.dart';
import 'package:foresight/data/realtime/realtime_service.dart';

/// The dev flavour's live prices, with no server: each market walks from its
/// fixture price, one tick every 2 seconds by default. The walk is seeded by
/// the ticker, so every run shows the same movement.
///
/// With [MockMarketPrices], a walk starts from the market's recorded price
/// and writes every tick back, so the mock API's prices, history and order
/// book match the live price (Sprint 21 spec M0).
final class MockRealtimeService implements RealtimeService {
  MockRealtimeService({
    required this._fixtures,
    this._interval = const Duration(seconds: 2),
    this._seed = 7,
    this._prices,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final FixtureLoader _fixtures;
  final MockMarketPrices? _prices;
  final Duration _interval;
  final int _seed;
  final DateTime Function() _now;
  final Map<String, StreamController<MarketTick>> _controllers =
      <String, StreamController<MarketTick>>{};
  final Map<String, ForegroundTimer> _timers = <String, ForegroundTimer>{};
  final StreamController<RealtimeStatus> _statusChanges =
      StreamController<RealtimeStatus>.broadcast();
  RealtimeStatus _status = RealtimeStatus.offline;
  bool _disposed = false;

  @override
  RealtimeStatus get status => _status;

  @override
  Stream<RealtimeStatus> get statusChanges => _statusChanges.stream;

  @override
  Stream<MarketTick> ticker(String ticker) {
    if (_disposed || !Validators.isMarketTicker(ticker)) {
      return const Stream<MarketTick>.empty();
    }
    return _controllers
        .putIfAbsent(
          ticker,
          () => StreamController<MarketTick>.broadcast(
            onListen: () => unawaited(_start(ticker)),
            onCancel: () => _stop(ticker),
          ),
        )
        .stream;
  }

  Future<void> _start(String ticker) async {
    final MarketSummary market;
    try {
      final json = await _fixtures.loadJson(
        MockRoutes.marketDetailFixture(ticker),
      );
      market = MarketDetail.fromJson(json).market;
    } on Object {
      // No fixture: a market that never ticks.
      return;
    }
    final controller = _controllers[ticker];
    if (_disposed ||
        controller == null ||
        !controller.hasListener ||
        _timers.containsKey(ticker)) {
      return;
    }
    final walk = _Walk(
      market,
      Random(_seed ^ MockMarketPrices.stableHash(ticker)),
      start: _prices?.recorded(ticker),
    );
    _timers[ticker] = ForegroundTimer(_interval, () {
      final tick = walk.next(_now().toUtc());
      _prices?.record(ticker, walk.cents);
      controller.add(tick);
    });
    _setStatus(RealtimeStatus.live);
  }

  void _stop(String ticker) {
    if (_disposed) return;
    _timers.remove(ticker)?.cancel();
    if (_timers.isEmpty) _setStatus(RealtimeStatus.offline);
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    for (final timer in _timers.values) {
      timer.cancel();
    }
    _timers.clear();
    _setStatus(RealtimeStatus.offline);
    final controllers = _controllers.values.toList();
    _controllers.clear();
    await Future.wait(<Future<void>>[
      for (final controller in controllers) controller.close(),
      _statusChanges.close(),
    ]);
  }

  void _setStatus(RealtimeStatus status) {
    if (_status == status || _statusChanges.isClosed) return;
    _status = status;
    _statusChanges.add(status);
  }
}

/// A random walk of the Yes price in whole cents, between 2 and 98 cents,
/// with a one-cent spread each side.
final class _Walk {
  _Walk(MarketSummary market, this._random, {int? start})
    : _ticker = market.ticker,
      cents = (start ?? (market.chance?.tenThousandths ?? 5000) ~/ 100).clamp(
        MockMarketPrices.lowest,
        MockMarketPrices.highest,
      ),
      _volume = market.volume?.whole ?? 0,
      _openInterest = market.openInterest?.whole ?? 0;

  final String _ticker;
  final Random _random;

  /// The Yes price of the last tick, in cents.
  int cents;
  int _volume;
  final int _openInterest;

  MarketTick next(DateTime time) {
    cents = (cents + _random.nextInt(5) - 2).clamp(2, 98);
    _volume += _random.nextInt(50);
    return MarketTick(
      ticker: _ticker,
      yesBid: Price((cents - 1) * 100),
      yesAsk: Price((cents + 1) * 100),
      lastPrice: Price(cents * 100),
      volume: Quantity.whole(_volume),
      openInterest: Quantity.whole(_openInterest),
      time: time,
    );
  }
}

import 'dart:async';
import 'dart:math';

import 'package:foresight/core/utils/foreground_timer.dart';
import 'package:foresight/core/utils/validators.dart';
import 'package:foresight/data/datasources/mock/fixture_loader.dart';
import 'package:foresight/data/datasources/mock/mock_routes.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/market_tick.dart';
import 'package:foresight/data/models/price.dart';
import 'package:foresight/data/realtime/realtime_service.dart';

/// The dev flavour's live prices, with no server: each market walks from its
/// fixture price, one tick every 2 seconds by default. The walk is seeded by
/// the ticker, so every run shows the same movement.
final class MockRealtimeService implements RealtimeService {
  MockRealtimeService({
    required this._fixtures,
    this._interval = const Duration(seconds: 2),
    this._seed = 7,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final FixtureLoader _fixtures;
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
    final walk = _Walk(market, Random(_seed ^ _stableHash(ticker)));
    _timers[ticker] = ForegroundTimer(
      _interval,
      () => controller.add(walk.next(_now().toUtc())),
    );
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

  /// FNV-1a: the same seed for a ticker on every run and platform.
  static int _stableHash(String value) {
    var hash = 0x811c9dc5;
    for (final unit in value.codeUnits) {
      hash = ((hash ^ unit) * 0x01000193) & 0xffffffff;
    }
    return hash;
  }
}

/// A random walk of the Yes price in whole cents, between 2 and 98 cents,
/// with a one-cent spread each side.
final class _Walk {
  _Walk(MarketSummary market, this._random)
    : _ticker = market.ticker,
      _cents = ((market.chance?.tenThousandths ?? 5000) ~/ 100).clamp(2, 98),
      _volume = market.volume?.whole ?? 0,
      _openInterest = market.openInterest?.whole ?? 0;

  final String _ticker;
  final Random _random;
  int _cents;
  int _volume;
  final int _openInterest;

  MarketTick next(DateTime time) {
    _cents = (_cents + _random.nextInt(5) - 2).clamp(2, 98);
    _volume += _random.nextInt(50);
    return MarketTick(
      ticker: _ticker,
      yesBid: Price((_cents - 1) * 100),
      yesAsk: Price((_cents + 1) * 100),
      lastPrice: Price(_cents * 100),
      volume: Quantity.whole(_volume),
      openInterest: Quantity.whole(_openInterest),
      time: time,
    );
  }
}

import 'dart:async';

import 'package:foresight/data/models/market_tick.dart';
import 'package:foresight/data/realtime/realtime_service.dart';

/// A [RealtimeService] for tests: [emit] sends a tick to the listeners of
/// its ticker, [setStatus] changes the status, and [listening] names the
/// tickers someone listens to.
class FakeRealtimeService implements RealtimeService {
  FakeRealtimeService({this._status = RealtimeStatus.offline});

  final Map<String, StreamController<MarketTick>> _controllers =
      <String, StreamController<MarketTick>>{};
  final StreamController<RealtimeStatus> _statusChanges =
      StreamController<RealtimeStatus>.broadcast(sync: true);
  RealtimeStatus _status;

  Set<String> get listening => <String>{
    for (final MapEntry(key: ticker, value: controller) in _controllers.entries)
      if (controller.hasListener) ticker,
  };

  @override
  Stream<MarketTick> ticker(String ticker) => _controllers
      .putIfAbsent(ticker, StreamController<MarketTick>.broadcast)
      .stream;

  void emit(MarketTick tick) => _controllers[tick.ticker]?.add(tick);

  @override
  RealtimeStatus get status => _status;

  @override
  Stream<RealtimeStatus> get statusChanges => _statusChanges.stream;

  void setStatus(RealtimeStatus status) {
    _status = status;
    _statusChanges.add(status);
  }
}

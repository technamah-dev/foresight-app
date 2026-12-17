import 'dart:async';

import 'package:foresight/core/utils/foreground_timer.dart';
import 'package:foresight/data/models/market_tick.dart';
import 'package:foresight/data/realtime/realtime_service.dart';

/// Keeps a screen's markets current. While the socket is live, ticks for
/// the watched tickers go to `onTick`. While it is not, `onPoll` runs every
/// `pollInterval` instead, so prices still move when realtime is down or
/// not configured yet.
final class LivePrices {
  LivePrices({
    required this._realtime,
    required this._onTick,
    required this._onPoll,
    this._pollInterval = defaultPollInterval,
  });

  static const Duration defaultPollInterval = Duration(seconds: 15);

  final RealtimeService _realtime;
  final void Function(MarketTick tick) _onTick;
  final Future<void> Function() _onPoll;
  final Duration _pollInterval;

  final Map<String, StreamSubscription<MarketTick>> _ticks =
      <String, StreamSubscription<MarketTick>>{};
  StreamSubscription<RealtimeStatus>? _status;
  ForegroundTimer? _poll;
  bool _polling = false;
  bool _disposed = false;

  /// The tickers listened to now.
  Set<String> get watching => Set<String>.unmodifiable(_ticks.keys);

  /// Whether a refresh runs on a timer, because the socket is not live.
  bool get isPolling => _poll?.isActive ?? false;

  /// Watches exactly [tickers]: new ones are subscribed and dropped ones
  /// cancelled, so the socket carries only what the screen shows. The first
  /// call also starts following the socket's status.
  void watch(Iterable<String> tickers) {
    if (_disposed) return;
    final wanted = tickers.toSet();
    for (final ticker in _ticks.keys.toList()) {
      if (!wanted.contains(ticker)) unawaited(_ticks.remove(ticker)?.cancel());
    }
    for (final ticker in wanted) {
      _ticks[ticker] ??= _realtime.ticker(ticker).listen(_onTick);
    }
    if (_status == null) {
      _status = _realtime.statusChanges.listen(_onStatus);
      _onStatus(_realtime.status);
    }
  }

  void _onStatus(RealtimeStatus status) {
    if (_disposed) return;
    if (status == RealtimeStatus.live) {
      _poll?.cancel();
      _poll = null;
    } else {
      _poll ??= ForegroundTimer(_pollInterval, () => unawaited(_pollOnce()));
    }
  }

  /// One refresh at a time: a slow one is not stacked under the next tick.
  Future<void> _pollOnce() async {
    if (_polling) return;
    _polling = true;
    try {
      await _onPoll();
    } finally {
      _polling = false;
    }
  }

  /// Stops listening and polling. It never waits on a cancel: a cancel's
  /// future can belong to another zone and stall a caller's teardown.
  void dispose() {
    _disposed = true;
    _poll?.cancel();
    _poll = null;
    unawaited(_status?.cancel());
    _ticks.values.map((tick) => tick.cancel()).forEach(unawaited);
    _ticks.clear();
  }
}

import 'dart:math';

/// Reconnect delays: exponential with full jitter. Attempt n waits a random
/// time up to min([cap], [base] × 2ⁿ), and never less than [floor], so a
/// failing server is not called in a tight loop.
final class Backoff {
  Backoff({
    this.base = const Duration(seconds: 1),
    this.cap = const Duration(seconds: 30),
    this.floor = const Duration(milliseconds: 250),
    Random? random,
  }) : _random = random ?? Random();

  final Duration base;
  final Duration cap;
  final Duration floor;
  final Random _random;
  int _attempt = 0;

  /// Attempts since the last [reset].
  int get attempt => _attempt;

  /// The wait before the next attempt.
  Duration next() {
    final ceiling = ceilingFor(_attempt).inMilliseconds;
    _attempt++;
    final wait = _random.nextInt(ceiling + 1);
    return Duration(milliseconds: max(wait, floor.inMilliseconds));
  }

  /// The longest wait of [attempt]: [base] doubled [attempt] times, capped.
  Duration ceilingFor(int attempt) {
    final capMs = cap.inMilliseconds;
    var ms = base.inMilliseconds;
    for (var i = 0; i < attempt && ms < capMs; i++) {
      ms *= 2;
    }
    return Duration(milliseconds: min(ms, capMs));
  }

  void reset() => _attempt = 0;
}

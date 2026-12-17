import 'dart:async';

/// Passes the first value at once, then at most one value per [interval]:
/// the latest that arrived during it. The last value of a burst is never
/// lost, only delayed until its interval ends.
final class LatestThrottle<T> {
  LatestThrottle(this.interval, this._emit);

  final Duration interval;
  final void Function(T value) _emit;
  Timer? _timer;
  (T,)? _pending;

  void add(T value) {
    if (_timer == null) {
      _emit(value);
      _timer = Timer(interval, _flush);
    } else {
      _pending = (value,);
    }
  }

  void _flush() {
    final pending = _pending;
    _pending = null;
    if (pending == null) {
      _timer = null;
      return;
    }
    _emit(pending.$1);
    _timer = Timer(interval, _flush);
  }

  /// Drops any waiting value; the next [add] passes at once.
  void cancel() {
    _timer?.cancel();
    _timer = null;
    _pending = null;
  }
}

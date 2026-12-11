/// One value that expires [ttl] after it was stored. A clock that runs
/// backwards also expires it, so a changed device clock never keeps stale
/// data alive.
final class TtlCache<T extends Object> {
  TtlCache({required this.ttl, DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final Duration ttl;
  final DateTime Function() _now;

  T? _value;
  DateTime? _storedAt;

  // Bumped by every clear, so a load that started before a clear never
  // stores its stale answer afterwards.
  int _generation = 0;

  /// The value, or null when nothing is stored or it has expired.
  T? get value {
    final storedAt = _storedAt;
    if (storedAt == null) return null;
    final now = _now();
    if (now.isBefore(storedAt) || now.difference(storedAt) >= ttl) {
      clear();
      return null;
    }
    return _value;
  }

  /// Identifies the current contents; see [update].
  int get generation => _generation;

  void put(T value) {
    _value = value;
    _storedAt = _now();
  }

  void clear() {
    _value = null;
    _storedAt = null;
    _generation++;
  }

  /// The stored value, or the result of [load], which is stored unless the
  /// cache was cleared while it ran. Errors from [load] are not stored.
  Future<T> getOrLoad(Future<T> Function() load) async {
    final cached = value;
    if (cached != null) return cached;
    final generation = _generation;
    final loaded = await load();
    if (generation == _generation) put(loaded);
    return loaded;
  }

  /// Replaces a fresh value with [change] of it, if the cache has not been
  /// cleared since [generation] was read. Does nothing when empty.
  void update(int generation, T Function(T value) change) {
    final current = value;
    if (current == null || generation != _generation) return;
    put(change(current));
  }
}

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

/// A [TtlCache] per key, at most [maxEntries] of them: using a key makes it
/// the newest, and the oldest key goes when a new one would pass the limit.
final class KeyedTtlCache<K extends Object, V extends Object> {
  KeyedTtlCache({required this.ttl, this.maxEntries = 32, this._now});

  final Duration ttl;
  final int maxEntries;
  final DateTime Function()? _now;

  /// Insertion order is age: the first key is the oldest.
  final Map<K, TtlCache<V>> _entries = <K, TtlCache<V>>{};

  /// The fresh value for [key], if any.
  V? operator [](K key) => _entries[key]?.value;

  int get length => _entries.length;

  /// As [TtlCache.getOrLoad], for [key].
  Future<V> getOrLoad(K key, Future<V> Function() load) {
    final cache = _entries.remove(key) ?? TtlCache<V>(ttl: ttl, now: _now);
    _entries[key] = cache;
    while (_entries.length > maxEntries) {
      _entries.remove(_entries.keys.first)!.clear();
    }
    return cache.getOrLoad(load);
  }

  void remove(K key) => _entries.remove(key)?.clear();

  void removeWhere(bool Function(K key) test) {
    _entries.keys.where(test).toList().forEach(remove);
  }

  /// Forgets every key. A load that is still running stores nothing.
  void clear() {
    for (final cache in _entries.values) {
      cache.clear();
    }
    _entries.clear();
  }
}

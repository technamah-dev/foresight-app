import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/utils/ttl_cache.dart';

void main() {
  late DateTime now;
  late TtlCache<String> cache;

  setUp(() {
    now = DateTime.utc(2026, 12, 12, 9);
    cache = TtlCache<String>(ttl: const Duration(minutes: 1), now: () => now);
  });

  test('is empty at first', () {
    expect(cache.value, isNull);
  });

  test('keeps a value until the ttl has passed', () {
    cache.put('a');
    now = now.add(const Duration(seconds: 59));
    expect(cache.value, 'a');

    now = now.add(const Duration(seconds: 1));
    expect(cache.value, isNull);
    now = now.subtract(const Duration(seconds: 30));
    expect(cache.value, isNull, reason: 'expired values are dropped');
  });

  test('a clock set back expires the value', () {
    cache.put('a');
    now = now.subtract(const Duration(seconds: 1));

    expect(cache.value, isNull);
  });

  test('clear empties it and changes the generation', () {
    cache.put('a');
    final before = cache.generation;

    cache.clear();

    expect(cache.value, isNull);
    expect(cache.generation, isNot(before));
  });

  test('defaults to the wall clock', () {
    final real = TtlCache<String>(ttl: const Duration(hours: 1))..put('a');
    expect(real.value, 'a');
  });

  group('getOrLoad', () {
    test('loads once, then serves the stored value', () async {
      var loads = 0;
      Future<String> load() async => 'v${++loads}';

      expect(await cache.getOrLoad(load), 'v1');
      expect(await cache.getOrLoad(load), 'v1');
      now = now.add(const Duration(minutes: 1));
      expect(await cache.getOrLoad(load), 'v2');
      expect(loads, 2);
    });

    test('does not store an answer that arrives after a clear', () async {
      final answer = Completer<String>();
      final loading = cache.getOrLoad(() => answer.future);

      cache.clear();
      answer.complete('stale');

      expect(await loading, 'stale');
      expect(cache.value, isNull);
    });

    test('stores nothing when the load fails', () async {
      await expectLater(
        cache.getOrLoad(() async => throw StateError('down')),
        throwsStateError,
      );
      expect(cache.value, isNull);
    });
  });

  group('update', () {
    test('changes a fresh value of the same generation', () {
      cache.put('a');

      cache.update(cache.generation, (value) => '${value}b');

      expect(cache.value, 'ab');
    });

    test('does nothing after a clear, when empty, or when expired', () {
      cache.put('a');
      final old = cache.generation;
      cache
        ..clear()
        ..put('new')
        ..update(old, (value) => 'changed');
      expect(cache.value, 'new');

      final empty = TtlCache<String>(ttl: const Duration(minutes: 1))
        ..update(0, (value) => 'changed');
      expect(empty.value, isNull);

      final generation = cache.generation;
      now = now.add(const Duration(minutes: 1));
      cache.update(generation, (value) => 'changed');
      expect(cache.value, isNull);
    });
  });
}

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/realtime/backoff.dart';

void main() {
  test('the ceiling doubles from 1 s up to the 30 s cap', () {
    final backoff = Backoff();

    expect(
      <int>[for (var n = 0; n < 8; n++) backoff.ceilingFor(n).inSeconds],
      <int>[1, 2, 4, 8, 16, 30, 30, 30],
    );
    expect(backoff.ceilingFor(1000), const Duration(seconds: 30));
  });

  test('every wait lies between the floor and its ceiling', () {
    final backoff = Backoff(random: Random(1));

    for (var n = 0; n < 200; n++) {
      final ceiling = backoff.ceilingFor(backoff.attempt);
      final wait = backoff.next();
      expect(wait, greaterThanOrEqualTo(const Duration(milliseconds: 250)));
      expect(wait, lessThanOrEqualTo(ceiling));
    }
    expect(backoff.attempt, 200);
  });

  test('the jitter comes from the seeded random, and spreads', () {
    List<Duration> run(int seed) {
      final backoff = Backoff(random: Random(seed));
      return <Duration>[for (var n = 0; n < 12; n++) backoff.next()];
    }

    expect(run(7), run(7));
    expect(run(7), isNot(run(8)));
    final late = run(3).skip(6).toSet();
    expect(late.length, greaterThan(1), reason: 'not every wait is the cap');
  });

  test('a reset starts again from the first ceiling', () {
    final backoff = Backoff(random: Random(2));
    for (var n = 0; n < 6; n++) {
      backoff.next();
    }

    backoff.reset();

    expect(backoff.attempt, 0);
    expect(backoff.next(), lessThanOrEqualTo(const Duration(seconds: 1)));
  });

  test('the floor wins over a tiny draw', () {
    final backoff = Backoff(random: _Zero());

    expect(backoff.next(), const Duration(milliseconds: 250));
  });
}

/// Always draws 0.
class _Zero implements Random {
  @override
  int nextInt(int max) => 0;

  @override
  double nextDouble() => 0;

  @override
  bool nextBool() => false;
}

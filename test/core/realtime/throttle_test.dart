import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/realtime/throttle.dart';

void main() {
  const interval = Duration(milliseconds: 250);

  test('the first value passes at once', () {
    fakeAsync((async) {
      final out = <int>[];
      LatestThrottle<int>(interval, out.add).add(1);

      expect(out, <int>[1]);
    });
  });

  test('during an interval only the latest value waits, then passes', () {
    fakeAsync((async) {
      final out = <int>[];
      final throttle = LatestThrottle<int>(interval, out.add)
        ..add(1)
        ..add(2)
        ..add(3);
      expect(out, <int>[1]);

      async.elapse(const Duration(milliseconds: 249));
      expect(out, <int>[1]);
      async.elapse(const Duration(milliseconds: 1));
      expect(out, <int>[1, 3]);

      throttle.add(4);
      async.elapse(interval);
      expect(out, <int>[1, 3, 4]);

      async.elapse(interval);
      throttle.add(5);
      expect(out, <int>[1, 3, 4, 5], reason: 'quiet again: passes at once');
    });
  });

  test('a steady stream passes at most 4 a second', () {
    fakeAsync((async) {
      final out = <int>[];
      final throttle = LatestThrottle<int>(interval, out.add);

      for (var i = 0; i < 100; i++) {
        throttle.add(i);
        async.elapse(const Duration(milliseconds: 10));
      }
      async.elapse(interval);

      expect(out.length, inInclusiveRange(4, 5));
      expect(out.last, 99, reason: 'the latest value is never lost');
    });
  });

  test('cancel drops the waiting value', () {
    fakeAsync((async) {
      final out = <int>[];
      final throttle = LatestThrottle<int>(interval, out.add)
        ..add(1)
        ..add(2)
        ..cancel();

      async.elapse(interval * 4);
      expect(out, <int>[1]);

      throttle.add(3);
      expect(out, <int>[1, 3]);
      expect(async.pendingTimers, hasLength(1));
      throttle.cancel();
      expect(async.pendingTimers, isEmpty);
    });
  });

  test('null is a value like any other', () {
    fakeAsync((async) {
      final out = <int?>[];
      LatestThrottle<int?>(interval, out.add)
        ..add(1)
        ..add(null);

      async.elapse(interval);
      expect(out, <int?>[1, null]);
    });
  });
}

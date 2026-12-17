import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/data/models/market_tick.dart';
import 'package:foresight/data/models/price.dart';
import 'package:foresight/data/realtime/live_prices.dart';
import 'package:foresight/data/realtime/realtime_service.dart';

import '../../helpers/app_lifecycle.dart';
import '../../helpers/fake_realtime_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeRealtimeService realtime;
  late List<MarketTick> ticks;
  late int polls;
  late Future<void> Function() onPoll;

  LivePrices make({Duration? interval}) => LivePrices(
    realtime: realtime,
    onTick: ticks.add,
    onPoll: () => onPoll(),
    pollInterval: interval ?? LivePrices.defaultPollInterval,
  );

  setUp(() {
    realtime = FakeRealtimeService();
    ticks = <MarketTick>[];
    polls = 0;
    onPoll = () async => polls++;
  });

  testWidgets('a background disconnect cannot start fallback polling', (
    tester,
  ) async {
    realtime = FakeRealtimeService(status: RealtimeStatus.live);
    final live = make()..watch(['A']);
    background(tester);
    realtime.setStatus(RealtimeStatus.offline);
    expect(live.isPolling, isFalse);
    await tester.pump(const Duration(minutes: 1));
    expect(polls, 0);
    foreground(tester);
    expect(live.isPolling, isTrue);
    await tester.pump(LivePrices.defaultPollInterval);
    expect(polls, 1);
    background(tester);
    expect(live.isPolling, isFalse);
    realtime.setStatus(RealtimeStatus.live);
    foreground(tester);
    await tester.pump(const Duration(minutes: 1));
    expect(polls, 1);
    live.dispose();
  });

  test('polls every 15 seconds by default', () {
    expect(LivePrices.defaultPollInterval, const Duration(seconds: 15));
  });

  test('passes on ticks for the watched tickers only', () {
    fakeAsync((async) {
      final live = make()..watch(<String>['A', 'B']);
      expect(live.watching, <String>{'A', 'B'});
      expect(realtime.listening, <String>{'A', 'B'});

      realtime
        ..emit(MarketTick(ticker: 'A', lastPrice: Price(4100)))
        ..emit(const MarketTick(ticker: 'C'));
      async.flushMicrotasks();
      expect(ticks.map((tick) => tick.ticker), <String>['A']);
      live.dispose();
    });
  });

  test('watching a new set drops the old tickers and keeps the shared one', () {
    fakeAsync((async) {
      final live = make()
        ..watch(<String>['A', 'B'])
        ..watch(<String>['B', 'C']);
      async.flushMicrotasks();

      expect(live.watching, <String>{'B', 'C'});
      expect(realtime.listening, <String>{'B', 'C'});

      live.watch(const <String>[]);
      async.flushMicrotasks();
      expect(realtime.listening, isEmpty);
      live.dispose();
    });
  });

  test('polls while the socket is not live, and stops when it is', () {
    fakeAsync((async) {
      final live = make()..watch(<String>['A']);
      expect(live.isPolling, isTrue);

      async.elapse(const Duration(seconds: 14));
      expect(polls, 0);
      async.elapse(const Duration(seconds: 1));
      expect(polls, 1);
      async.elapse(const Duration(seconds: 30));
      expect(polls, 3);

      realtime.setStatus(RealtimeStatus.live);
      expect(live.isPolling, isFalse);
      async.elapse(const Duration(minutes: 1));
      expect(polls, 3);

      realtime.setStatus(RealtimeStatus.connecting);
      expect(live.isPolling, isTrue);
      async.elapse(const Duration(seconds: 15));
      expect(polls, 4);
      live.dispose();
    });
  });

  test('a live socket at the start means no polling', () {
    fakeAsync((async) {
      realtime = FakeRealtimeService(status: RealtimeStatus.live);
      final live = make()..watch(<String>['A']);

      expect(live.isPolling, isFalse);
      async.elapse(const Duration(minutes: 1));
      expect(polls, 0);
      live.dispose();
    });
  });

  test('follows the status from the first watch, even with no tickers', () {
    fakeAsync((async) {
      final live = make(interval: const Duration(seconds: 5));
      expect(live.isPolling, isFalse);
      async.elapse(const Duration(seconds: 10));
      expect(polls, 0);

      live.watch(const <String>[]);
      async.elapse(const Duration(seconds: 5));
      expect(polls, 1);
      live.dispose();
    });
  });

  test('a slow refresh is never stacked under the next one', () {
    fakeAsync((async) {
      final slow = Completer<void>();
      onPoll = () {
        polls++;
        return slow.future;
      };
      final live = make()..watch(<String>['A']);

      async.elapse(const Duration(seconds: 45));
      expect(polls, 1);

      slow.complete();
      async.elapse(const Duration(seconds: 15));
      expect(polls, 2);
      live.dispose();
    });
  });

  test('a failed refresh does not stop the polling', () {
    fakeAsync((async) {
      onPoll = () async {
        polls++;
        throw StateError('refresh failed');
      };
      final errors = <Object>[];
      runZonedGuarded(() {
        make().watch(<String>['A']);
      }, (error, _) => errors.add(error));

      async.elapse(const Duration(seconds: 30));
      expect(polls, 2);
      expect(errors, hasLength(2));
    });
  });

  test(
    'dispose stops ticks, polling and status, and later calls do nothing',
    () {
      fakeAsync((async) {
        final live = make()
          ..watch(<String>['A'])
          ..dispose();
        async.flushMicrotasks();

        expect(live.isPolling, isFalse);
        expect(live.watching, isEmpty);
        expect(realtime.listening, isEmpty);

        realtime
          ..setStatus(RealtimeStatus.offline)
          ..emit(const MarketTick(ticker: 'A'));
        live.watch(<String>['B']);
        async
          ..flushMicrotasks()
          ..elapse(const Duration(minutes: 1));

        expect(ticks, isEmpty);
        expect(polls, 0);
        expect(realtime.listening, isEmpty);
        expect(live.isPolling, isFalse);
      });
    },
  );
}

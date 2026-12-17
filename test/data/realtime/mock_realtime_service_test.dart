import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/data/datasources/mock/fixture_loader.dart';
import 'package:foresight/data/datasources/mock/mock_market_prices.dart';
import 'package:foresight/data/models/market_tick.dart';
import 'package:foresight/data/models/price.dart';
import 'package:foresight/data/realtime/mock_realtime_service.dart';
import 'package:foresight/data/realtime/realtime_service.dart';

import '../../helpers/app_lifecycle.dart';
import '../../helpers/disk_asset_bundle.dart';

const _cpi = 'SAMPLE-CPI-27JAN';
final DateTime _now = DateTime.utc(2026, 12, 12, 9);

MockRealtimeService _build() => MockRealtimeService(
  fixtures: FixtureLoader(bundle: DiskAssetBundle()),
  now: () => _now,
);

String _describe(MarketTick tick) =>
    '${tick.lastPrice!.tenThousandths}/${tick.volume!.whole}';

/// The ticks [ticker] sends in [time].
List<MarketTick> _ticks(String ticker, Duration time) {
  final ticks = <MarketTick>[];
  fakeAsync((async) {
    final service = _build();
    service.ticker(ticker).listen(ticks.add);
    async.elapse(time);
    unawaited(service.dispose());
  });
  return ticks;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a walk loaded while paused starts on resume', (tester) async {
    final service = _build();
    final ticks = <MarketTick>[];
    background(tester);
    service.ticker(_cpi).listen(ticks.add);
    await tester.pump();
    await tester.pump(const Duration(minutes: 1));
    expect(ticks, isEmpty);
    foreground(tester);
    await tester.pump(const Duration(seconds: 2));
    expect(ticks, hasLength(1));
    await service.dispose();
  });

  test('one tick every 2 s, walking from the fixture price', () {
    final ticks = _ticks(_cpi, const Duration(seconds: 21));

    expect(ticks, hasLength(10));
    var previous = 4200;
    var volume = 18250;
    for (final tick in ticks) {
      final last = tick.lastPrice!.tenThousandths;
      expect((last - previous).abs(), lessThanOrEqualTo(200));
      expect(last % 100, 0, reason: 'whole cents');
      expect(tick.yesBid, Price(last - 100));
      expect(tick.yesAsk, Price(last + 100));
      expect(tick.volume!.whole, greaterThanOrEqualTo(volume));
      expect(tick.openInterest!.whole, 7420);
      expect(tick.ticker, _cpi);
      expect(tick.time, _now);
      previous = last;
      volume = tick.volume!.whole;
    }
  });

  test('the same movement on every run; each market its own', () {
    const time = Duration(seconds: 41);
    final first = _ticks(_cpi, time).map(_describe).toList();

    expect(_ticks(_cpi, time).map(_describe), first);
    expect(_ticks('SAMPLE-BTC-27JAN-100K', time).map(_describe), isNot(first));
  });

  test('prices stay between 1 and 99 cents', () {
    for (final tick in _ticks(_cpi, const Duration(minutes: 30))) {
      expect(tick.yesBid, greaterThanOrEqualTo(Price(100)));
      expect(tick.yesAsk, lessThanOrEqualTo(Price(9900)));
    }
  });

  test('live while a market ticks; offline when the last listener leaves', () {
    fakeAsync((async) {
      final service = _build();
      final statuses = <RealtimeStatus>[];
      service.statusChanges.listen(statuses.add);
      final ticks = <MarketTick>[];

      final subscription = service.ticker(_cpi).listen(ticks.add);
      async.flushMicrotasks();
      expect(service.status, RealtimeStatus.live);

      unawaited(subscription.cancel());
      async.elapse(const Duration(seconds: 10));
      expect(ticks, isEmpty);
      expect(service.status, RealtimeStatus.offline);
      expect(statuses, <RealtimeStatus>[
        RealtimeStatus.live,
        RealtimeStatus.offline,
      ]);
    });
  });

  test('leaving while the fixture loads starts nothing', () {
    fakeAsync((async) {
      final service = _build();

      unawaited(service.ticker(_cpi).listen(null).cancel());
      unawaited(service.ticker(_cpi).listen(null).cancel());
      async.elapse(const Duration(seconds: 10));

      expect(service.status, RealtimeStatus.offline);
      expect(async.pendingTimers, isEmpty);
    });
  });

  test('listening twice at once starts one walk', () {
    fakeAsync((async) {
      final service = _build();
      final ticks = <MarketTick>[];
      unawaited(service.ticker(_cpi).listen(ticks.add).cancel());
      service.ticker(_cpi).listen(ticks.add);

      async.elapse(const Duration(seconds: 3));

      expect(ticks, hasLength(1));
      expect(async.pendingTimers, hasLength(1));
      unawaited(service.dispose());
    });
  });

  test('a market without a fixture, or a bad ticker, never ticks', () {
    fakeAsync((async) {
      final service = _build();
      final ticks = <MarketTick>[];
      var done = false;

      service.ticker('SAMPLE-NONE').listen(ticks.add);
      service.ticker('bad ticker').listen(null, onDone: () => done = true);
      async.elapse(const Duration(seconds: 10));

      expect(ticks, isEmpty);
      expect(done, isTrue);
      expect(service.status, RealtimeStatus.offline);
    });
  });

  test('dispose stops every walk and closes the streams', () {
    fakeAsync((async) {
      final service = _build();
      var tickerDone = false;
      var statusDone = false;
      service.ticker(_cpi).listen(null, onDone: () => tickerDone = true);
      service.statusChanges.listen(null, onDone: () => statusDone = true);
      async.flushMicrotasks();

      unawaited(service.dispose());
      async.flushMicrotasks();

      expect(tickerDone, isTrue);
      expect(statusDone, isTrue);
      expect(service.status, RealtimeStatus.offline);
      expect(async.pendingTimers, isEmpty);
      var lateDone = false;
      service.ticker(_cpi).listen(null, onDone: () => lateDone = true);
      unawaited(service.dispose());
      async.flushMicrotasks();
      expect(lateDone, isTrue);
    });
  });

  test('with shared prices, every tick is recorded and a walk resumes', () {
    fakeAsync((async) {
      final fixtures = FixtureLoader(bundle: DiskAssetBundle());
      final prices = MockMarketPrices(fixtures);
      final service = MockRealtimeService(
        fixtures: fixtures,
        prices: prices,
        now: () => _now,
      );
      final ticks = <MarketTick>[];
      var subscription = service.ticker(_cpi).listen(ticks.add);
      async.elapse(const Duration(seconds: 7));
      expect(ticks, hasLength(3));
      expect(
        prices.recorded(_cpi),
        ticks.last.lastPrice!.tenThousandths ~/ 100,
      );
      unawaited(subscription.cancel());
      async.flushMicrotasks();

      // Watched again: the walk goes on from where it stopped.
      prices.record(_cpi, 80);
      ticks.clear();
      subscription = service.ticker(_cpi).listen(ticks.add);
      async.elapse(const Duration(seconds: 3));
      expect(ticks, hasLength(1));
      expect(
        (ticks.single.lastPrice!.tenThousandths ~/ 100 - 80).abs(),
        lessThanOrEqualTo(2),
      );
      unawaited(subscription.cancel());
      unawaited(service.dispose());
      async.flushMicrotasks();
    });
  });

  test('defaults: the wall clock', () async {
    final service = MockRealtimeService(
      fixtures: FixtureLoader(bundle: DiskAssetBundle()),
    );
    final first = await service.ticker(_cpi).first;

    expect(
      first.time!.difference(DateTime.now().toUtc()).abs(),
      lessThan(const Duration(minutes: 1)),
    );
    await service.dispose();
  }, timeout: const Timeout(Duration(seconds: 10)));
}

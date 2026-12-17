import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/utils/foreground_timer.dart';

import '../../helpers/app_lifecycle.dart';

void main() {
  const interval = Duration(seconds: 15);

  testWidgets('resume starts one fresh interval with no catch-up burst', (
    tester,
  ) async {
    var ticks = 0;
    final timer = ForegroundTimer(interval, () => ticks++);
    await tester.pump(const Duration(seconds: 14));
    background(tester);
    expect(timer.isActive, isFalse);
    await tester.pump(const Duration(hours: 1));
    foreground(tester);
    await tester.pump(const Duration(seconds: 14));
    expect(ticks, 0);
    await tester.pump(const Duration(seconds: 1));
    expect(ticks, 1);
    await tester.pump(interval);
    expect(ticks, 2);
    timer.cancel();
  });

  testWidgets('a detached timer can be cancelled permanently', (tester) async {
    background(tester);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.detached);
    final timer = ForegroundTimer(interval, () => fail('timer fired'));
    expect(timer.isActive, isFalse);
    timer
      ..cancel()
      ..cancel();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(interval);
    expect(timer.isActive, isFalse);
  });

  group('pause (Sprint 19)', () {
    testWidgets('a short pause costs no tick; resume restarts the interval', (
      tester,
    ) async {
      var ticks = 0;
      final timer = ForegroundTimer(interval, () => ticks++)..pause();
      expect(timer.isPaused, isTrue);
      expect(timer.isActive, isFalse);
      await tester.pump(const Duration(seconds: 14));
      timer.resume();
      expect(ticks, 0);
      expect(timer.isActive, isTrue);

      await tester.pump(const Duration(seconds: 14));
      expect(ticks, 0);
      await tester.pump(const Duration(seconds: 1));
      expect(ticks, 1);
      timer.cancel();
    });

    testWidgets('a pause of a full interval or more ticks once on resume', (
      tester,
    ) async {
      var ticks = 0;
      final timer = ForegroundTimer(interval, () => ticks++)..pause();
      await tester.pump(const Duration(minutes: 5));
      expect(ticks, 0);
      timer.resume();
      expect(ticks, 1);

      await tester.pump(interval);
      expect(ticks, 2);
      timer.cancel();
    });

    testWidgets('resuming in the background ticks nothing until foreground', (
      tester,
    ) async {
      var ticks = 0;
      final timer = ForegroundTimer(interval, () => ticks++)..pause();
      await tester.pump(interval);
      background(tester);
      timer.resume();
      expect(ticks, 0);
      expect(timer.isActive, isFalse);

      foreground(tester);
      expect(timer.isActive, isTrue);
      await tester.pump(interval);
      expect(ticks, 1);
      timer.cancel();
    });

    testWidgets(
      'pausing twice, resuming twice and after cancel change nothing',
      (tester) async {
        var ticks = 0;
        final timer = ForegroundTimer(interval, () => ticks++)
          ..pause()
          ..pause();
        await tester.pump(const Duration(seconds: 10));
        timer
          ..resume()
          ..resume();
        await tester.pump(const Duration(seconds: 10));
        expect(ticks, 0);

        timer
          ..cancel()
          ..pause()
          ..resume();
        await tester.pump(interval * 2);
        expect(ticks, 0);
        expect(timer.isPaused, isFalse);
      },
    );

    testWidgets('cancel while paused leaves no timer behind', (tester) async {
      final timer = ForegroundTimer(interval, () => fail('timer fired'))
        ..pause()
        ..cancel();
      await tester.pump(interval * 2);
      expect(timer.isActive, isFalse);
    });
  });
}

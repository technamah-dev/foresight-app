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
}

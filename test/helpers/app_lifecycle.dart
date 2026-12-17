import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Follow the same transitions as a mobile app leaving and returning.
void background(WidgetTester tester) {
  tester.binding
    ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
    ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
    ..handleAppLifecycleStateChanged(AppLifecycleState.paused);
}

void foreground(WidgetTester tester) {
  tester.binding
    ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
    ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
    ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
}

/// Check the same pause, resume and disposal transitions against actual
/// repository reads on each of the three practice screens.
Future<void> expectForegroundRefresh(
  WidgetTester tester, {
  required int Function() reads,
  required VoidCallback close,
}) async {
  await tester.pump();
  background(tester);
  await tester.pump(const Duration(minutes: 1));
  expect(reads(), 1);
  foreground(tester);
  await tester.pump(const Duration(seconds: 15));
  expect(reads(), 2);
  background(tester);
  close();
  foreground(tester);
  await tester.pump(const Duration(minutes: 1));
  expect(reads(), 2);
}

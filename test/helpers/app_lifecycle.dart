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

/// Checks a screen's refresh timer while another page covers it (Sprint 19):
/// nothing while covered, one catch-up read after a long cover, none after
/// a short one, and a timer that starts paused when covered before it
/// exists. [reads] counts the screen's reads; [open] starts a fresh screen
/// and returns its pause, resume and close.
Future<void> expectCoveredPause(
  WidgetTester tester, {
  required int Function() reads,
  required ({VoidCallback pause, VoidCallback resume, VoidCallback close})
  Function({required bool coveredFirst})
  open,
}) async {
  var screen = open(coveredFirst: false);
  await tester.pump();
  expect(reads(), 1);

  screen.pause();
  await tester.pump(const Duration(minutes: 1));
  expect(reads(), 1);
  screen.resume();
  await tester.pump();
  expect(reads(), 2);

  screen.pause();
  await tester.pump(const Duration(seconds: 10));
  screen.resume();
  await tester.pump();
  expect(reads(), 2);
  await tester.pump(const Duration(seconds: 15));
  expect(reads(), 3);
  screen.close();

  screen = open(coveredFirst: true);
  await tester.pump();
  expect(reads(), 4);
  await tester.pump(const Duration(minutes: 1));
  expect(reads(), 4);
  screen.resume();
  await tester.pump();
  expect(reads(), 5);
  screen.close();
  await tester.pump(const Duration(minutes: 1));
  expect(reads(), 5);
}

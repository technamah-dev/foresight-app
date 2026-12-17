import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/app/startup/session_reminder_service.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/services/analytics_service.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/models/limits.dart';

import '../../helpers/fake_dialog_service.dart';
import '../../helpers/fake_engagement_repositories.dart';
import '../../helpers/fake_navigation_service.dart';
import '../../helpers/fake_session_manager.dart';
import '../../helpers/recording_analytics_service.dart';

const _minute = Duration(minutes: 1);

Limits _limits(int? minutes) => Limits(
  sessionReminderMinutes: minutes,
  reminderOptions: const <int>[1, 15, 30, 60],
);

/// Reads the limits only when [answer] completes.
class _SlowLimits extends FakeLimitsRepository {
  final Completer<Result<Limits>> answer = Completer<Result<Limits>>();

  @override
  Future<Result<Limits>> limits() => answer.future;
}

/// Keeps every reminder open until [close] is called.
class _HeldDialog extends FakeDialogService {
  Completer<bool> _open = Completer<bool>();

  void close({required bool openSettings}) {
    _open.complete(openSettings);
    _open = Completer<bool>();
  }

  @override
  Future<bool> confirm({
    required String titleKey,
    required String messageKey,
    required String confirmKey,
    String cancelKey = 'common.cancel',
    bool destructive = false,
    Map<String, String> messageParams = const <String, String>{},
  }) {
    unawaited(
      super.confirm(
        titleKey: titleKey,
        messageKey: messageKey,
        confirmKey: confirmKey,
        cancelKey: cancelKey,
        messageParams: messageParams,
      ),
    );
    return _open.future;
  }
}

void main() {
  late FakeSessionManager session;
  late FakeLimitsRepository limits;
  late FakeDialogService dialog;
  late FakeNavigationService navigation;
  late RecordingAnalyticsService analytics;
  late Duration clockShift;

  setUp(() {
    session = FakeSessionManager(isAuthenticated: true);
    limits = FakeLimitsRepository(_limits(30));
    dialog = FakeDialogService(confirmAnswer: false);
    navigation = FakeNavigationService();
    analytics = RecordingAnalyticsService();
    clockShift = Duration.zero;
  });

  TimedSessionReminderService make(FakeAsync async) =>
      TimedSessionReminderService(
        session: session,
        limits: limits,
        dialog: dialog,
        navigation: navigation,
        analytics: analytics,
        now: () => DateTime.utc(2026, 12, 12).add(async.elapsed + clockShift),
        listenToLifecycle: false,
      );

  /// Starts [service] and lets the limits arrive.
  TimedSessionReminderService started(FakeAsync async) {
    final service = make(async);
    unawaited(service.init());
    async.flushMicrotasks();
    return service;
  }

  List<String?> shownMinutes() => <String?>[
    for (final confirm in dialog.confirms) confirm.messageParams['minutes'],
  ];

  test('every 30 minutes of the session, a reminder', () {
    fakeAsync((async) {
      final service = started(async);
      expect(service.minutes, 30);

      async.elapse(_minute * 30 - const Duration(seconds: 1));
      expect(dialog.confirms, isEmpty);
      async
        ..elapse(const Duration(seconds: 1))
        ..elapse(_minute * 30);

      expect(shownMinutes(), <String>['30', '60']);
      final confirm = dialog.confirms.first;
      expect(confirm.titleKey, 'session_reminder.title');
      expect(confirm.messageKey, 'session_reminder.message');
      expect(confirm.confirmKey, 'session_reminder.settings');
      expect(confirm.cancelKey, 'common.ok');
      expect(
        analytics.events.whereType<SessionReminderShown>().map(
          (event) => event.minutes,
        ),
        <int>[30, 60],
      );
      expect(navigation.calls, isEmpty);
      service.dispose();
    });
  });

  test('Session reminders opens the Limits screen', () {
    fakeAsync((async) {
      dialog.confirmAnswer = true;
      final service = started(async);

      async.elapse(_minute * 30);

      expect(navigation.calls.single.route, Routes.limits);
      service.dispose();
    });
  });

  test('one minute reads as one minute', () {
    fakeAsync((async) {
      limits = FakeLimitsRepository(_limits(1));
      final service = started(async);

      async.elapse(_minute);

      expect(dialog.confirms.single.messageKey, 'session_reminder.message_one');
      service.dispose();
    });
  });

  test('off, unreadable or signed out: no reminder', () {
    fakeAsync((async) {
      limits = FakeLimitsRepository(_limits(null));
      final off = started(async);
      limits = FakeLimitsRepository(_limits(30))
        ..readFailure = const NetworkFailure();
      final unreadable = started(async);
      session = FakeSessionManager();
      final signedOut = started(async);

      async.elapse(const Duration(hours: 3));

      expect(dialog.confirms, isEmpty);
      expect(<int?>[
        off.minutes,
        unreadable.minutes,
        signedOut.minutes,
      ], everyElement(isNull));
      off.dispose();
      unreadable.dispose();
      signedOut.dispose();
    });
  });

  test('signing in starts a count; signing out ends it', () {
    fakeAsync((async) {
      session = FakeSessionManager();
      final service = started(async);
      async.elapse(_minute * 50);

      session.controller.add(SessionEvent.signedIn);
      async
        ..flushMicrotasks()
        ..elapse(_minute * 30);
      expect(shownMinutes(), <String>['30']);

      session.controller.add(SessionEvent.signedOut);
      async
        ..flushMicrotasks()
        ..elapse(const Duration(hours: 2));
      expect(dialog.confirms, hasLength(1));
      expect(service.minutes, isNull);

      session.controller.add(SessionEvent.signedIn);
      async.flushMicrotasks();
      session.controller.add(SessionEvent.expired);
      async
        ..flushMicrotasks()
        ..elapse(const Duration(hours: 2));
      expect(dialog.confirms, hasLength(1));
      service.dispose();
    });
  });

  test('a short time away pauses the count', () {
    fakeAsync((async) {
      final service = started(async);
      async.elapse(_minute * 20);

      service
        ..handleLifecycle(AppLifecycleState.inactive)
        ..handleLifecycle(AppLifecycleState.hidden)
        ..handleLifecycle(AppLifecycleState.paused);
      async.elapse(_minute * 29);
      expect(service.elapsed, _minute * 20);
      service
        ..handleLifecycle(AppLifecycleState.hidden)
        ..handleLifecycle(AppLifecycleState.inactive)
        ..handleLifecycle(AppLifecycleState.resumed)
        ..handleLifecycle(AppLifecycleState.resumed);
      async.elapse(_minute * 10 - const Duration(seconds: 1));
      expect(dialog.confirms, isEmpty);
      async.elapse(const Duration(seconds: 1));

      expect(shownMinutes(), <String>['30']);
      service.dispose();
    });
  });

  test('30 minutes away or more starts a new session', () {
    fakeAsync((async) {
      final service = started(async);
      async.elapse(_minute * 30);
      expect(shownMinutes(), <String>['30']);
      async.elapse(_minute * 20);

      service.handleLifecycle(AppLifecycleState.paused);
      async.elapse(TimedSessionReminderService.restartAfter);
      service.handleLifecycle(AppLifecycleState.resumed);
      expect(service.elapsed, Duration.zero);
      async.elapse(_minute * 30);

      expect(shownMinutes(), <String>['30', '30']);
      service.dispose();
    });
  });

  test('signed out, the app going away changes nothing', () {
    fakeAsync((async) {
      session = FakeSessionManager();
      final service = started(async)
        ..handleLifecycle(AppLifecycleState.paused)
        ..handleLifecycle(AppLifecycleState.resumed);

      expect(service.elapsed, Duration.zero);
      service.dispose();
    });
  });

  test('a new reminder time counts from the session so far', () {
    fakeAsync((async) {
      final service = started(async);
      async.elapse(_minute * 40);
      expect(shownMinutes(), <String>['30']);

      service.minutes = 15;
      async.elapse(_minute * 5);
      expect(shownMinutes(), <String>['30', '45']);

      service.minutes = 0;
      expect(service.minutes, isNull);
      async.elapse(const Duration(hours: 2));
      expect(dialog.confirms, hasLength(2));

      // At 165 minutes, every 45 next means 180.
      service.minutes = 45;
      async.elapse(_minute * 15 - const Duration(seconds: 1));
      expect(shownMinutes(), <String>['30', '45']);
      async.elapse(const Duration(seconds: 1));
      expect(shownMinutes(), <String>['30', '45', '180']);

      // Never the same time twice: 30 after 180 is 210, not 180 again.
      service.minutes = 30;
      async.elapse(_minute * 30);
      expect(shownMinutes(), <String>['30', '45', '180', '210']);
      service.dispose();
    });
  });

  test('a reminder left open is not stacked with the next', () {
    fakeAsync((async) {
      final held = _HeldDialog();
      dialog = held;
      final service = started(async);

      async.elapse(_minute * 60);
      expect(shownMinutes(), <String>['30']);
      held.close(openSettings: true);
      async
        ..flushMicrotasks()
        ..elapse(_minute * 30);

      expect(shownMinutes(), <String>['30', '90']);
      expect(navigation.calls, hasLength(1));
      service.dispose();
      held.close(openSettings: true);
      async.flushMicrotasks();
      expect(navigation.calls, hasLength(1));
    });
  });

  test('limits that arrive after sign-out are dropped', () {
    fakeAsync((async) {
      final slow = _SlowLimits();
      limits = slow;
      final service = started(async);

      session.controller.add(SessionEvent.signedOut);
      async.flushMicrotasks();
      slow.answer.complete(Ok<Limits>(_limits(15)));
      async
        ..flushMicrotasks()
        ..elapse(const Duration(hours: 1));

      expect(service.minutes, isNull);
      expect(dialog.confirms, isEmpty);
      service.dispose();
    });
  });

  test('a clock set back adds no time', () {
    fakeAsync((async) {
      final service = started(async);
      async.elapse(_minute * 10);

      clockShift = -const Duration(hours: 1);

      expect(service.elapsed, Duration.zero);
      service.dispose();
    });
  });

  test('init listens once; dispose stops listening', () {
    fakeAsync((async) {
      session = FakeSessionManager();
      final service = make(async);
      unawaited(service.init());
      unawaited(service.init());
      async.flushMicrotasks();
      service.dispose();

      session.controller.add(SessionEvent.signedIn);
      async
        ..flushMicrotasks()
        ..elapse(const Duration(hours: 1));

      expect(service.minutes, isNull);
      expect(dialog.confirms, isEmpty);
    });
  });

  testWidgets('follows the app lifecycle while signed in', (tester) async {
    var now = DateTime.utc(2026, 12, 12);
    final service = TimedSessionReminderService(
      session: session,
      limits: limits,
      dialog: dialog,
      navigation: navigation,
      analytics: analytics,
      now: () => now,
    );
    await service.init();

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    now = now.add(_minute * 5);
    expect(service.elapsed, Duration.zero);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    now = now.add(_minute * 2);
    expect(service.elapsed, _minute * 2);

    service.dispose();
  });
}

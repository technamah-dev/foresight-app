import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/app/startup/push_notifications.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:foresight/data/models/device.dart';

import '../../helpers/fake_dialog_service.dart';
import '../../helpers/fake_engagement_repositories.dart';
import '../../helpers/fake_navigation_service.dart';
import '../../helpers/fake_push_service.dart';
import '../../helpers/fake_session_manager.dart';

const _ticker = 'SAMPLE-CPI-27JAN';

void main() {
  late FakeSessionManager session;
  late FakePushService push;
  late FakeAlertsRepository alerts;

  setUp(() {
    session = FakeSessionManager(
      isAuthenticated: true,
      hasAcceptedCurrentDisclosures: true,
    );
    push = FakePushService(permitted: true);
    alerts = FakeAlertsRepository();
  });

  tearDown(() async {
    await push.close();
    await session.close();
  });

  group('DeviceRegistration', () {
    DeviceRegistration make() => DeviceRegistration(
      session: session,
      push: push,
      alerts: alerts,
      platform: DevicePlatform.android,
    );

    test('a restored session sends the token once', () async {
      final registration = make()..start();
      await pumpEventQueue();
      await registration.register();

      expect(alerts.devices, hasLength(1));
      expect(alerts.devices.single.token, 'fake-push-token');
      expect(alerts.devices.single.platform, DevicePlatform.android);
      registration.dispose();
    });

    test('without permission, a session or a usable token: nothing', () async {
      push.permitted = false;
      final registration = make()..start();
      await pumpEventQueue();

      push
        ..permitted = true
        ..currentToken = 'has space';
      await registration.register();
      session = FakeSessionManager();
      await DeviceRegistration(
        session: session,
        push: push,
        alerts: alerts,
        platform: DevicePlatform.ios,
      ).register();

      expect(alerts.devices, isEmpty);
      registration.dispose();
    });

    test('every sign-in sends it again; so does a new token', () async {
      session = FakeSessionManager();
      final registration = make()..start();
      await pumpEventQueue();
      expect(alerts.devices, isEmpty);

      session.isAuthenticated = true;
      session.controller.add(SessionEvent.signedIn);
      await pumpEventQueue();
      session.controller
        ..add(SessionEvent.signedOut)
        ..add(SessionEvent.signedIn);
      await pumpEventQueue();
      push.currentToken = 'fake-push-token-2';
      push.refreshes.add('fake-push-token-2');
      await pumpEventQueue();

      expect(alerts.devices.map((device) => device.token), <String>[
        'fake-push-token',
        'fake-push-token',
        'fake-push-token-2',
      ]);
      registration.dispose();
    });

    for (final event in [SessionEvent.signedOut, SessionEvent.expired]) {
      test('a new session waits for token invalidation on $event', () async {
        final registration = make()..start();
        await pumpEventQueue();
        push.unregisterGate = Completer<void>();
        session.controller
          ..add(event)
          ..add(SessionEvent.signedIn);
        await pumpEventQueue();
        expect(push.unregistrations, 1);
        expect(alerts.devices, hasLength(1));
        push.currentToken = 'replacement-token';
        push.unregisterGate!.complete();
        await pumpEventQueue();
        expect(alerts.devices.last.token, 'replacement-token');
        registration.dispose();
      });
    }

    test('a failed send is tried again', () async {
      alerts.registerFailure = const NetworkFailure();
      final registration = make()..start();
      await pumpEventQueue();
      expect(alerts.devices, isEmpty);

      alerts.registerFailure = null;
      push.refreshes.add('fake-push-token');
      await pumpEventQueue();

      expect(alerts.devices, hasLength(1));
      registration.dispose();
    });

    test('start listens once; dispose stops listening', () async {
      final registration = make()
        ..start()
        ..start();
      await pumpEventQueue();
      expect(alerts.calls.where((call) => call == 'register'), hasLength(1));

      registration.dispose();
      push.refreshes.add('fake-push-token-2');
      session.controller.add(SessionEvent.signedIn);
      await pumpEventQueue();

      expect(alerts.calls.where((call) => call == 'register'), hasLength(1));
    });
  });

  group('PushOpener', () {
    late FakeNavigationService navigation;
    late FakeDialogService dialog;

    setUp(() {
      navigation = FakeNavigationService();
      dialog = FakeDialogService();
    });

    PushOpener make() => PushOpener(
      push: push,
      session: session,
      navigation: navigation,
      dialog: dialog,
    )..start();

    test('a tapped alert opens its market', () async {
      final opener = make()..start();

      push.opened.add(_ticker);
      await pumpEventQueue();

      expect(navigation.calls.single.route, Routes.marketDetailOf(_ticker));
      opener.dispose();
    });

    test('one that arrives while open offers View', () async {
      final opener = make();

      push.received.add(_ticker);
      await pumpEventQueue();

      final action = dialog.actions.single;
      expect(action.messageKey, 'push.alert_received');
      expect(action.actionKey, 'push.view');
      expect(navigation.calls, isEmpty);
      action.onAction();
      expect(navigation.calls.single.route, Routes.marketDetailOf(_ticker));
      opener.dispose();
    });

    test('signed out or not onboarded: the app opens as usual', () async {
      session = FakeSessionManager(isAuthenticated: true);
      final opener = make();

      push.opened.add(_ticker);
      push.received.add(_ticker);
      await pumpEventQueue();

      expect(navigation.calls, isEmpty);
      expect(dialog.actions, isEmpty);
      opener.dispose();
      push.opened.add(_ticker);
      await pumpEventQueue();
      expect(navigation.calls, isEmpty);
    });
  });
}

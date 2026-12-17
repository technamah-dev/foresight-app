import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/app/startup/session_expiry_listener.dart';
import 'package:foresight/core/services/session_service.dart';

import '../../helpers/fake_navigation_service.dart';
import '../../helpers/fake_session_manager.dart';

void main() {
  late FakeSessionManager session;
  late FakeNavigationService navigation;
  late SessionExpiryListener listener;

  const toWelcome = (
    method: 'offAllNamed',
    route: Routes.welcome,
    arguments: null,
  );

  setUp(() {
    session = FakeSessionManager();
    navigation = FakeNavigationService();
    listener = SessionExpiryListener(session: session, navigation: navigation);
  });

  tearDown(() async {
    listener.dispose();
    await session.close();
  });

  Future<void> emit(SessionEvent event) async {
    session.emit(event);
    await pumpEventQueue();
  }

  test('an expired session goes to Welcome and clears the stack', () async {
    listener.start();

    await emit(SessionEvent.expired);

    expect(navigation.calls, <NavigationCall>[toWelcome]);
  });

  test('sign-in and sign-out are left to the screens that asked', () async {
    listener.start();

    await emit(SessionEvent.signedIn);
    await emit(SessionEvent.signedOut);

    expect(navigation.calls, isEmpty);
  });

  test('does nothing before start', () async {
    await emit(SessionEvent.expired);

    expect(navigation.calls, isEmpty);
  });

  test('a second start does not navigate twice', () async {
    listener
      ..start()
      ..start();

    await emit(SessionEvent.expired);

    expect(navigation.calls, <NavigationCall>[toWelcome]);
  });

  test('dispose stops it, and start resumes it', () async {
    listener
      ..start()
      ..dispose();
    await emit(SessionEvent.expired);
    expect(navigation.calls, isEmpty);

    listener.start();
    await emit(SessionEvent.expired);
    expect(navigation.calls, <NavigationCall>[toWelcome]);
  });
}

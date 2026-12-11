import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/middlewares/auth_middleware.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/fake_session_service.dart';

class _MockSessionService extends Mock implements SessionService;

void main() {
  tearDown(Get.reset);

  group('AuthMiddleware (constructor injection)', () {
    test('lets the user through when there is a session', () {
      final middleware = AuthMiddleware(
        session: FakeSessionService(isAuthenticated: true),
      );

      expect(middleware.redirect(Routes.home), isNull);
    });

    test('redirects to Routes.welcome otherwise', () {
      final middleware = AuthMiddleware(session: FakeSessionService());

      final settings = middleware.redirect(Routes.home);

      expect(settings?.name, Routes.welcome);
      expect(settings?.arguments, isNull);
    });

    test('reads only isAuthenticated, on every call', () {
      final session = _MockSessionService();
      when(() => session.isAuthenticated).thenReturn(false);
      final middleware = AuthMiddleware(session: session);

      expect(middleware.redirect(Routes.home)?.name, Routes.welcome);
      when(() => session.isAuthenticated).thenReturn(true);
      expect(middleware.redirect(Routes.home), isNull);

      verify(() => session.isAuthenticated).called(2);
      verifyNoMoreInteractions(session);
    });

    test('runs at priority 20 unless told otherwise', () {
      final session = FakeSessionService();

      expect(AuthMiddleware(session: session).priority, 20);
      expect(AuthMiddleware(session: session, priority: 1).priority, 1);
    });
  });

  group('AuthMiddleware (Get.find fallback)', () {
    test('resolves SessionService lazily, at redirect time', () {
      // Built before anything is registered, like the page table.
      final middleware = AuthMiddleware();
      final session = FakeSessionService();
      Get.put<SessionService>(session);

      expect(middleware.redirect(Routes.home)?.name, Routes.welcome);

      session.isAuthenticated = true;
      expect(middleware.redirect(Routes.home), isNull);
    });

    test('prefers the injected service over the registered one', () {
      Get.put<SessionService>(FakeSessionService());
      final middleware = AuthMiddleware(
        session: FakeSessionService(isAuthenticated: true),
      );

      expect(middleware.redirect(Routes.home), isNull);
    });
  });
}

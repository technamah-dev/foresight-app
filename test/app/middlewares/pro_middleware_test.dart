import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/middlewares/pro_middleware.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/fake_session_service.dart';

class _MockSessionService extends Mock implements SessionService;

void main() {
  tearDown(Get.reset);

  group('ProMiddleware (constructor injection)', () {
    test('lets the user through when the user is entitled to Pro', () {
      final middleware = ProMiddleware(
        session: FakeSessionService(isPro: true),
      );

      expect(middleware.redirect(Routes.aiBrief), isNull);
    });

    test('redirects to Routes.pro otherwise', () {
      final middleware = ProMiddleware(session: FakeSessionService());

      final settings = middleware.redirect(Routes.aiBrief);

      expect(settings?.name, Routes.pro);
      expect(settings?.arguments, isNull);
    });

    test('reads only isPro, on every call', () {
      final session = _MockSessionService();
      when(() => session.isPro).thenReturn(false);
      final middleware = ProMiddleware(session: session);

      expect(middleware.redirect(Routes.aiBrief)?.name, Routes.pro);
      when(() => session.isPro).thenReturn(true);
      expect(middleware.redirect(Routes.aiBrief), isNull);

      verify(() => session.isPro).called(2);
      verifyNoMoreInteractions(session);
    });

    test('runs at priority 50 unless told otherwise', () {
      final session = FakeSessionService();

      expect(ProMiddleware(session: session).priority, 50);
      expect(ProMiddleware(session: session, priority: 1).priority, 1);
    });
  });

  group('ProMiddleware (Get.find fallback)', () {
    test('resolves SessionService lazily, at redirect time', () {
      // Built before anything is registered, like the page table.
      final middleware = ProMiddleware();
      final session = FakeSessionService();
      Get.put<SessionService>(session);

      expect(middleware.redirect(Routes.aiBrief)?.name, Routes.pro);

      session.isPro = true;
      expect(middleware.redirect(Routes.aiBrief), isNull);
    });

    test('prefers the injected service over the registered one', () {
      Get.put<SessionService>(FakeSessionService());
      final middleware = ProMiddleware(
        session: FakeSessionService(isPro: true),
      );

      expect(middleware.redirect(Routes.aiBrief), isNull);
    });
  });
}

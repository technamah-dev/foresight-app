import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/middlewares/eligibility_middleware.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/fake_session_service.dart';

class _MockSessionService extends Mock implements SessionService;

void main() {
  tearDown(Get.reset);

  group('EligibilityMiddleware (constructor injection)', () {
    test('lets the user through when the server allows real money', () {
      final middleware = EligibilityMiddleware(
        session: FakeSessionService(isRealMoneyEligible: true),
      );

      expect(middleware.redirect(Routes.portfolio), isNull);
    });

    test('redirects to Routes.home otherwise', () {
      final middleware = EligibilityMiddleware(session: FakeSessionService());

      final settings = middleware.redirect(Routes.portfolio);

      expect(settings?.name, Routes.home);
      expect(settings?.arguments, isNull);
    });

    test('reads only isRealMoneyEligible, on every call', () {
      final session = _MockSessionService();
      when(() => session.isRealMoneyEligible).thenReturn(false);
      final middleware = EligibilityMiddleware(session: session);

      expect(middleware.redirect(Routes.portfolio)?.name, Routes.home);
      when(() => session.isRealMoneyEligible).thenReturn(true);
      expect(middleware.redirect(Routes.portfolio), isNull);

      verify(() => session.isRealMoneyEligible).called(2);
      verifyNoMoreInteractions(session);
    });

    test('runs at priority 40 unless told otherwise', () {
      final session = FakeSessionService();

      expect(EligibilityMiddleware(session: session).priority, 40);
      expect(EligibilityMiddleware(session: session, priority: 1).priority, 1);
    });
  });

  group('EligibilityMiddleware (Get.find fallback)', () {
    test('resolves SessionService lazily, at redirect time', () {
      // Built before anything is registered, like the page table.
      final middleware = EligibilityMiddleware();
      final session = FakeSessionService();
      Get.put<SessionService>(session);

      expect(middleware.redirect(Routes.portfolio)?.name, Routes.home);

      session.isRealMoneyEligible = true;
      expect(middleware.redirect(Routes.portfolio), isNull);
    });

    test('prefers the injected service over the registered one', () {
      Get.put<SessionService>(FakeSessionService());
      final middleware = EligibilityMiddleware(
        session: FakeSessionService(isRealMoneyEligible: true),
      );

      expect(middleware.redirect(Routes.portfolio), isNull);
    });
  });
}

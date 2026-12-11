import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/middlewares/onboarding_middleware.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/fake_session_service.dart';

class _MockSessionService extends Mock implements SessionService;

void main() {
  tearDown(Get.reset);

  group('OnboardingMiddleware (constructor injection)', () {
    test('lets the user through when the current disclosures are accepted', () {
      final middleware = OnboardingMiddleware(
        session: FakeSessionService(hasAcceptedCurrentDisclosures: true),
      );

      expect(middleware.redirect(Routes.home), isNull);
    });

    test('redirects to Routes.ageRisk otherwise', () {
      final middleware = OnboardingMiddleware(session: FakeSessionService());

      final settings = middleware.redirect(Routes.home);

      expect(settings?.name, Routes.ageRisk);
      expect(settings?.arguments, isNull);
    });

    test('reads only hasAcceptedCurrentDisclosures, on every call', () {
      final session = _MockSessionService();
      when(() => session.hasAcceptedCurrentDisclosures).thenReturn(false);
      final middleware = OnboardingMiddleware(session: session);

      expect(middleware.redirect(Routes.home)?.name, Routes.ageRisk);
      when(() => session.hasAcceptedCurrentDisclosures).thenReturn(true);
      expect(middleware.redirect(Routes.home), isNull);

      verify(() => session.hasAcceptedCurrentDisclosures).called(2);
      verifyNoMoreInteractions(session);
    });

    test('runs at priority 30 unless told otherwise', () {
      final session = FakeSessionService();

      expect(OnboardingMiddleware(session: session).priority, 30);
      expect(OnboardingMiddleware(session: session, priority: 1).priority, 1);
    });
  });

  group('OnboardingMiddleware (Get.find fallback)', () {
    test('resolves SessionService lazily, at redirect time', () {
      // Built before anything is registered, like the page table.
      final middleware = OnboardingMiddleware();
      final session = FakeSessionService();
      Get.put<SessionService>(session);

      expect(middleware.redirect(Routes.home)?.name, Routes.ageRisk);

      session.hasAcceptedCurrentDisclosures = true;
      expect(middleware.redirect(Routes.home), isNull);
    });

    test('prefers the injected service over the registered one', () {
      Get.put<SessionService>(FakeSessionService());
      final middleware = OnboardingMiddleware(
        session: FakeSessionService(hasAcceptedCurrentDisclosures: true),
      );

      expect(middleware.redirect(Routes.home), isNull);
    });
  });
}

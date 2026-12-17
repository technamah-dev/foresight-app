import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/middlewares/screen_protection_middleware.dart';
import 'package:foresight/core/security/screen_protected.dart';
import 'package:foresight/core/security/screen_protection_service.dart';
import 'package:get/get.dart';

import '../../helpers/fake_screen_protection_service.dart';

const _home = '/';
const _secret = '/secret';

void main() {
  tearDown(Get.reset);

  Future<void> pumpApp(
    WidgetTester tester,
    ScreenProtectionMiddleware middleware,
  ) async {
    await tester.pumpWidget(
      GetMaterialApp(
        initialRoute: _home,
        getPages: [
          GetPage<void>(name: _home, page: () => const Text('home')),
          GetPage<void>(
            name: _secret,
            page: () => const Text('secret'),
            middlewares: [middleware],
          ),
        ],
        defaultTransition: Transition.noTransition,
        transitionDuration: Duration.zero,
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('protects the page while it is on screen', (tester) async {
    final service = FakeScreenProtectionService();
    await pumpApp(tester, ScreenProtectionMiddleware(service: service));
    expect(service.acquireCalls, 0);

    unawaited(Get.toNamed<void>(_secret));
    await tester.pumpAndSettle();

    expect(find.text('secret'), findsOneWidget);
    expect(find.byType(ScreenProtected), findsOneWidget);
    expect(service.isProtected, isTrue);

    Get.back<void>();
    await tester.pumpAndSettle();

    expect(find.text('home'), findsOneWidget);
    expect(service.acquireCalls, 1);
    expect(service.releaseCalls, 1);
    expect(service.isProtected, isFalse);
  });

  testWidgets('pages without the middleware are not protected', (tester) async {
    final service = FakeScreenProtectionService();
    await pumpApp(tester, ScreenProtectionMiddleware(service: service));

    expect(find.text('home'), findsOneWidget);
    expect(find.byType(ScreenProtected), findsNothing);
    expect(service.acquireCalls, 0);
  });

  testWidgets('resolves the registered service lazily, at build time', (
    tester,
  ) async {
    // Built before anything is registered, like the page table.
    final middleware = ScreenProtectionMiddleware();
    final service = FakeScreenProtectionService();
    Get.put<ScreenProtectionService>(service);
    await pumpApp(tester, middleware);

    unawaited(Get.toNamed<void>(_secret));
    await tester.pumpAndSettle();

    expect(service.isProtected, isTrue);
  });

  test('never redirects and runs at priority 0 unless told otherwise', () {
    final service = FakeScreenProtectionService();
    final middleware = ScreenProtectionMiddleware(service: service);

    expect(middleware.redirect(_secret), isNull);
    expect(middleware.priority, 0);
    expect(
      ScreenProtectionMiddleware(service: service, priority: 3).priority,
      3,
    );
  });
}

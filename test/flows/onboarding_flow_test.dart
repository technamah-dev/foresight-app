// The whole onboarding over the dev mock API (assets/mocks), from the first
// screen to Home, and account deletion back to Welcome.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/app.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:get/get.dart';

import '../helpers/fake_biometric_service.dart';
import '../helpers/fake_dialog_service.dart';
import '../helpers/fake_session_manager.dart';
import '../helpers/mock_api_client.dart';
import '../helpers/recording_analytics_service.dart';
import '../helpers/test_initial_binding.dart';

void main() {
  late FakeSessionManager session;
  late FakeDialogService dialog;
  late RecordingAnalyticsService analytics;

  setUp(() {
    session = FakeSessionManager();
    dialog = FakeDialogService();
    analytics = RecordingAnalyticsService();
  });

  tearDown(() async {
    Get.reset();
    await session.close();
  });

  Future<void> boot(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ForesightApp(
        initialBinding: TestInitialBinding(
          session: session,
          api: mockApiClient(),
          biometrics: FakeBiometricService(),
          dialog: dialog,
          analytics: analytics,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('a new user goes from Launch to Home, then deletes the '
      'account', (tester) async {
    await boot(tester);
    expect(Get.currentRoute, Routes.welcome);

    await tap(tester, find.text('Get started'));
    expect(Get.currentRoute, Routes.signUp);

    await tester.enterText(
      find.byKey(const ValueKey<String>('phone_number')),
      '98765 43210',
    );
    await tap(tester, find.text('Send code'));
    expect(Get.currentRoute, Routes.otp);
    expect(find.text('We sent a 6-digit code to •••• 3210.'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '123456');
    await tester.pumpAndSettle();
    expect(session.isAuthenticated, isTrue);
    expect(session.signIns.single.accessToken, 'mock-access-token-1');

    // Launch loaded the server state: practice only, nothing accepted.
    expect(Get.currentRoute, Routes.regionCheck);
    expect(find.text("You're in practice mode"), findsOneWidget);
    expect(session.isRealMoneyEligible, isFalse);
    expect(session.hasAcceptedCurrentDisclosures, isFalse);

    await tap(tester, find.text('Continue'));
    expect(Get.currentRoute, Routes.ageRisk);
    expect(find.text('[TODO: legal copy: risk disclosure]'), findsOneWidget);

    await tap(
      tester,
      find.ancestor(
        of: find.text('Date of birth'),
        matching: find.byType(InputDecorator),
      ),
    );
    await tester.enterText(
      find.descendant(
        of: find.byType(Dialog),
        matching: find.byType(TextField),
      ),
      '01/31/1990',
    );
    await tap(tester, find.text('OK'));
    await tap(tester, find.byType(Checkbox));
    await tap(tester, find.text('Continue'));

    expect(Get.currentRoute, Routes.home);
    expect(session.hasAcceptedCurrentDisclosures, isTrue);
    expect(Get.key.currentState!.canPop(), isFalse);
    expect(analytics.names, <String>[
      'onboarding_started',
      'otp_requested',
      'signed_in',
      'region_checked',
      'disclosures_accepted',
    ]);

    unawaited(Get.toNamed<Object?>(Routes.accountDeletion));
    await tester.pumpAndSettle();
    await tap(tester, find.byType(Checkbox));
    await tap(tester, find.text('Send deletion code'));
    await tester.enterText(find.byType(TextField), '123456');
    await tester.pumpAndSettle();
    await tap(tester, find.text('Delete my account'));

    expect(dialog.confirms.single.destructive, isTrue);
    expect(session.signOuts, <bool>[false]);
    expect(session.isAuthenticated, isFalse);
    expect(Get.currentRoute, Routes.welcome);
    expect(Get.key.currentState!.canPop(), isFalse);
    expect(dialog.messages, <String>['account_deletion.done']);
  });

  testWidgets('a wrong-looking number never leaves Sign up', (tester) async {
    await boot(tester);
    await tap(tester, find.text('I already have an account'));

    await tester.enterText(
      find.byKey(const ValueKey<String>('phone_number')),
      '123',
    );
    await tap(tester, find.text('Send code'));

    expect(Get.currentRoute, Routes.signUp);
    expect(find.text('Enter a valid phone number.'), findsOneWidget);
  });

  testWidgets('a restored, onboarded-looking session still goes through '
      'the server check', (tester) async {
    // The dev mock always reports the disclosures as not accepted.
    session
      ..isAuthenticated = true
      ..hasAcceptedCurrentDisclosures = true;

    await boot(tester);

    expect(Get.currentRoute, Routes.regionCheck);
    expect(session.hasAcceptedCurrentDisclosures, isFalse);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/app.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:get/get.dart';

import 'test_initial_binding.dart';

/// Sample markets of the dev mock API (assets/mocks).
const bitcoin = 'SAMPLE-BTC-27JAN-100K';
const bitcoinTitle =
    r'[Sample] Will Bitcoin be above $100,000 at the end of January 27?';
const inflation = 'SAMPLE-CPI-27JAN';
const inflationTitle =
    '[Sample] Will monthly CPI inflation be above 0.3% in December?';

/// Brings [finder] on screen, taps it and lets the app settle.
Future<void> tapAndSettle(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Starts the whole app over [binding] on a 400×900 screen and walks a
/// restored session through onboarding to Home. The binding's session must
/// be signed in: the dev mock still reports the disclosures as not accepted,
/// so Launch sends the user through the region check and Age and risk. A
/// region check that allows real money skips the region check screen, which
/// explains practice mode: pass [realMoneyAllowed] then.
Future<void> bootToHome(
  WidgetTester tester,
  TestInitialBinding binding, {
  bool realMoneyAllowed = false,
}) async {
  await tester.binding.setSurfaceSize(const Size(400, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(ForesightApp(initialBinding: binding));
  await tester.pumpAndSettle();
  if (realMoneyAllowed) {
    expect(Get.currentRoute, Routes.ageRisk);
  } else {
    expect(Get.currentRoute, Routes.regionCheck);
    await tapAndSettle(tester, find.text('Continue'));
  }
  await tapAndSettle(
    tester,
    find.ancestor(
      of: find.text('Date of birth'),
      matching: find.byType(InputDecorator),
    ),
  );
  await tester.enterText(
    find.descendant(of: find.byType(Dialog), matching: find.byType(TextField)),
    '01/31/1990',
  );
  await tapAndSettle(tester, find.text('OK'));
  await tapAndSettle(tester, find.byType(Checkbox));
  await tapAndSettle(tester, find.text('Continue'));
  expect(Get.currentRoute, Routes.home);
}

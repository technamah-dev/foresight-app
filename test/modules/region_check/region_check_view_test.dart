import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/app/widgets/practice_disclaimer.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/models/eligibility.dart';
import 'package:foresight/data/repositories/account_repository.dart';
import 'package:foresight/data/repositories/eligibility_repository.dart';
import 'package:foresight/modules/region_check/region_check_view.dart';
import 'package:foresight/modules/region_check/region_check_view_model.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/fake_dialog_service.dart';
import '../../helpers/fake_navigation_service.dart';
import '../../helpers/fake_session_manager.dart';
import '../../helpers/recording_analytics_service.dart';
import '../../helpers/screen_harness.dart';

class _Eligibility extends Mock implements EligibilityRepository;

class _Account extends Mock implements AccountRepository;

void main() {
  late _Eligibility eligibility;
  late _Account account;
  late FakeSessionManager session;
  late FakeNavigationService navigation;

  setUp(() {
    eligibility = _Eligibility();
    account = _Account();
    session = FakeSessionManager(isAuthenticated: true);
    navigation = FakeNavigationService();
  });

  tearDown(() async {
    Get.reset();
    await session.close();
  });

  Future<void> open(
    WidgetTester tester, {
    Result<Eligibility>? answer,
    double textScale = 1,
  }) async {
    when(() => eligibility.check()).thenAnswer(
      (_) async =>
          answer ??
          const Ok<Eligibility>(
            Eligibility(practiceAllowed: true, realMoneyAllowed: false),
          ),
    );
    Get.put<RegionCheckViewModel>(
      RegionCheckViewModel(
        eligibility: eligibility,
        account: account,
        session: session,
        navigation: navigation,
        dialog: FakeDialogService(),
        analytics: RecordingAnalyticsService(),
      ),
    );
    await pumpScreen(tester, const RegionCheckView(), textScale: textScale);
    await tester.pump();
  }

  Future<void> tap(WidgetTester tester, String label) async {
    await tester.ensureVisible(find.text(label));
    await tester.pump();
    await tester.tap(find.text(label));
    await tester.pump();
  }

  testWidgets('blocked: sign out or delete the account, at 200% text', (
    tester,
  ) async {
    await open(
      tester,
      answer: const Ok<Eligibility>(
        Eligibility(practiceAllowed: false, realMoneyAllowed: false),
      ),
      textScale: 2,
    );

    expect(find.text('Not available in your region'), findsOneWidget);
    await expectAccessibleScreen(tester);
    expect(find.byType(PracticeDisclaimer), findsNothing);
    await tap(tester, 'Delete account');
    await tap(tester, 'Sign out');

    expect(navigation.calls.first.route, Routes.accountDeletion);
    expect(session.signOuts, <bool>[false]);
    expect(navigation.calls.last.route, Routes.welcome);
  });

  testWidgets('practice only: explains, notifies once, continues', (
    tester,
  ) async {
    when(() => account.requestRealMoneyNotification())
        .thenAnswer((_) async => const Ok<void>(null));
    await open(tester);
    await expectAccessibleScreen(tester);

    expect(find.text("You're in practice mode"), findsOneWidget);
    expect(find.byType(PracticeDisclaimer), findsOneWidget);
    await tap(tester, 'Notify me when real money is available');
    expect(find.text("We'll let you know"), findsOneWidget);
    await tap(tester, 'Continue');

    verify(() => account.requestRealMoneyNotification()).called(1);
    expect(navigation.calls.single.route, Routes.ageRisk);
  });

  testWidgets('real money available: continue', (tester) async {
    await open(
      tester,
      answer: const Ok<Eligibility>(
        Eligibility(practiceAllowed: true, realMoneyAllowed: true),
      ),
    );

    expect(find.text('Real money is available in your region'), findsOneWidget);
    expect(find.textContaining('Notify me'), findsNothing);
    await tap(tester, 'Continue');
    expect(navigation.calls.single.route, Routes.ageRisk);
  });

  testWidgets('a failure offers Retry', (tester) async {
    await open(tester, answer: const Err<Eligibility>(NetworkFailure()));

    expect(find.textContaining("You're offline"), findsOneWidget);
    await tap(tester, 'Try again');
    verify(() => eligibility.check()).called(2);
  });
}

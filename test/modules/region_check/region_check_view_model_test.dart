import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/eligibility.dart';
import 'package:foresight/data/repositories/account_repository.dart';
import 'package:foresight/data/repositories/eligibility_repository.dart';
import 'package:foresight/modules/region_check/region_check_view_model.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/fake_dialog_service.dart';
import '../../helpers/fake_navigation_service.dart';
import '../../helpers/fake_session_manager.dart';
import '../../helpers/recording_analytics_service.dart';

class _Eligibility extends Mock implements EligibilityRepository;

class _Account extends Mock implements AccountRepository;

void main() {
  late _Eligibility eligibility;
  late _Account account;
  late FakeSessionManager session;
  late FakeNavigationService navigation;
  late FakeDialogService dialog;
  late RecordingAnalyticsService analytics;
  late RegionCheckViewModel viewModel;

  void answer({required bool practice, required bool realMoney}) {
    when(() => eligibility.check()).thenAnswer(
      (_) async => Ok<Eligibility>(
        Eligibility(practiceAllowed: practice, realMoneyAllowed: realMoney),
      ),
    );
  }

  setUp(() {
    eligibility = _Eligibility();
    account = _Account();
    session = FakeSessionManager(isAuthenticated: true);
    navigation = FakeNavigationService();
    dialog = FakeDialogService();
    analytics = RecordingAnalyticsService();
    viewModel = RegionCheckViewModel(
      eligibility: eligibility,
      account: account,
      session: session,
      navigation: navigation,
      dialog: dialog,
      analytics: analytics,
    );
  });

  tearDown(() => session.close());

  for (final (practice, realMoney, status) in <(bool, bool, RegionStatus)>[
    (false, false, RegionStatus.blocked),
    (false, true, RegionStatus.blocked),
    (true, false, RegionStatus.practiceOnly),
    (true, true, RegionStatus.realMoney),
  ]) {
    test('practice=$practice realMoney=$realMoney is $status', () async {
      answer(practice: practice, realMoney: realMoney);

      await viewModel.load();

      final state = viewModel.state.value;
      expect(state, isA<ViewData<RegionStatus>>());
      expect((state as ViewData<RegionStatus>).data, status);
      expect(analytics.events.single.parameters, <String, Object>{
        'practice_allowed': practice,
        'real_money_allowed': realMoney,
      });
    });
  }

  test('a failure shows the error; Retry loads again', () async {
    when(() => eligibility.check())
        .thenAnswer((_) async => const Err<Eligibility>(TimeoutFailure()));
    expect(viewModel.state.value, isA<ViewLoading<RegionStatus>>());

    await viewModel.load();
    expect(viewModel.state.value, isA<ViewFailure<RegionStatus>>());

    answer(practice: true, realMoney: false);
    final retry = viewModel.load();
    expect(viewModel.state.value, isA<ViewLoading<RegionStatus>>());
    await retry;
    expect(viewModel.state.value, isA<ViewData<RegionStatus>>());
  });

  test('onReady loads', () async {
    answer(practice: true, realMoney: false);

    viewModel.onReady();
    await pumpEventQueue();

    expect(viewModel.state.value, isA<ViewData<RegionStatus>>());
  });

  test('Notify me asks once, then thanks the user', () async {
    when(() => account.requestRealMoneyNotification())
        .thenAnswer((_) async => const Ok<void>(null));

    final first = viewModel.notifyMe();
    expect(viewModel.notifying.value, isTrue);
    await viewModel.notifyMe();
    await first;
    await viewModel.notifyMe();

    verify(() => account.requestRealMoneyNotification()).called(1);
    expect(viewModel.notifyRequested.value, isTrue);
    expect(viewModel.notifying.value, isFalse);
    expect(dialog.messages, <String>['region_check.notify_done']);
    expect(analytics.names, <String>['real_money_notify_requested']);
  });

  test('a failed Notify me shows why and can be tried again', () async {
    when(() => account.requestRealMoneyNotification())
        .thenAnswer((_) async => const Err<void>(NetworkFailure()));

    await viewModel.notifyMe();
    await viewModel.notifyMe();

    verify(() => account.requestRealMoneyNotification()).called(2);
    expect(viewModel.notifyRequested.value, isFalse);
    expect(dialog.messages, <String>['failure.network', 'failure.network']);
  });

  test('Continue opens Age and risk; Delete account opens deletion', () {
    viewModel
      ..continueToAgeRisk()
      ..deleteAccount();

    expect(navigation.calls.map((call) => (call.method, call.route)), [
      ('toNamed', Routes.ageRisk),
      ('toNamed', Routes.accountDeletion),
    ]);
  });

  test('Sign out ends the session and goes to Welcome', () async {
    await viewModel.signOut();

    expect(session.signOuts, <bool>[false]);
    expect(navigation.calls.single.method, 'offAllNamed');
    expect(navigation.calls.single.route, Routes.welcome);
  });
}

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/core/config/feature_flags.dart';
import 'package:foresight/core/config/flavor.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/security/rasp_service.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/eligibility.dart';
import 'package:foresight/data/repositories/eligibility_repository.dart';
import 'package:foresight/domain/real_money_gate.dart';
import 'package:foresight/modules/real_money/eligibility_gate/eligibility_gate_view_model.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/fake_navigation_service.dart';
import '../../../helpers/fake_rasp_service.dart';
import '../../../helpers/fake_session_manager.dart';

class _Eligibility extends Mock implements EligibilityRepository;

const _allowed = Eligibility(practiceAllowed: true, realMoneyAllowed: true);
const _practiceOnly = Eligibility(
  practiceAllowed: true,
  realMoneyAllowed: false,
);

void main() {
  late _Eligibility eligibility;
  late FakeSessionManager session;
  late FeatureFlagService flags;
  late FakeRaspService rasp;
  late FakeNavigationService navigation;

  setUp(() {
    eligibility = _Eligibility();
    session = FakeSessionManager(
      isAuthenticated: true,
      hasAcceptedCurrentDisclosures: true,
      isRealMoneyEligible: true,
    );
    flags = FeatureFlagService(
      flavor: Flavor.staging,
      realMoneyAllowedByBuild: true,
    )..remote = const FeatureFlags(realMoneyTrading: true);
    rasp = FakeRaspService();
    navigation = FakeNavigationService();
    when(() => eligibility.check())
        .thenAnswer((_) async => const Ok<Eligibility>(_allowed));
  });

  tearDown(() => rasp.close());

  EligibilityGateViewModel make() => EligibilityGateViewModel(
    eligibility: eligibility,
    session: session,
    gate: RealMoneyGate(flags: flags, session: session, rasp: rasp),
    navigation: navigation,
  );

  RealMoneyAccess? access(EligibilityGateViewModel viewModel) =>
      switch (viewModel.state.value) {
        ViewData(:final data) => data,
        _ => null,
      };

  List<String?> routes() => [for (final call in navigation.calls) call.route];

  test('opening it reads the region check again', () async {
    final viewModel = make()..onReady();
    await pumpEventQueue();

    expect(access(viewModel), RealMoneyAccess.open);
    verify(() => eligibility.check()).called(1);
  });

  test('eligible on a clean device: every step opens', () async {
    final viewModel = make();
    await viewModel.load();

    viewModel
      ..openVerify()
      ..openDeposit()
      ..openWithdraw()
      ..openLimits();

    expect(routes(), <String>[
      Routes.realMoneyVerify,
      Routes.realMoneyDeposit,
      Routes.realMoneyWithdraw,
      Routes.limits,
    ]);
  });

  test('the region check says no: not in your region, and the guards learn '
      'it', () async {
    when(() => eligibility.check())
        .thenAnswer((_) async => const Ok<Eligibility>(_practiceOnly));
    final viewModel = make();
    await viewModel.load();

    viewModel.openDeposit();

    expect(access(viewModel), RealMoneyAccess.notInRegion);
    expect(session.isRealMoneyEligible, isFalse);
    expect(navigation.calls, isEmpty);
  });

  test('the flag went off: not available right now', () async {
    flags.remote = const FeatureFlags();
    final viewModel = make();
    await viewModel.load();

    viewModel.openVerify();

    expect(access(viewModel), RealMoneyAccess.off);
    expect(navigation.calls, isEmpty);
  });

  test(
    'a compromised device: the steps are blocked, Limits still opens',
    () async {
      rasp.emit(SecuritySignal.hooks);
      final viewModel = make();
      await viewModel.load();

      viewModel
        ..openVerify()
        ..openDeposit()
        ..openWithdraw()
        ..openLimits();

      expect(access(viewModel), RealMoneyAccess.blocked);
      expect(routes(), <String>[Routes.limits]);
    },
  );

  test(
    'a failed check shows the failure; trying again reads it again',
    () async {
      when(() => eligibility.check())
          .thenAnswer((_) async => const Err<Eligibility>(NetworkFailure()));
      final viewModel = make();
      await viewModel.load();

      viewModel.openVerify();

      expect(viewModel.state.value, isA<ViewFailure<RealMoneyAccess>>());
      expect(navigation.calls, isEmpty);
      expect(session.isRealMoneyEligible, isTrue);

      when(() => eligibility.check())
          .thenAnswer((_) async => const Ok<Eligibility>(_allowed));
      await viewModel.load();

      expect(access(viewModel), RealMoneyAccess.open);
    },
  );

  test('closed while the check runs, it applies nothing', () async {
    final answer = Completer<Result<Eligibility>>();
    when(() => eligibility.check()).thenAnswer((_) => answer.future);
    final viewModel = make();

    final loading = viewModel.load();
    viewModel.onClose();
    answer.complete(const Ok<Eligibility>(_practiceOnly));
    await loading;

    expect(viewModel.state.value, isA<ViewLoading<RealMoneyAccess>>());
    expect(session.isRealMoneyEligible, isTrue);
  });

  test('only the latest check counts', () async {
    final first = Completer<Result<Eligibility>>();
    var calls = 0;
    when(() => eligibility.check()).thenAnswer((_) {
      calls++;
      return calls == 1
          ? first.future
          : Future<Result<Eligibility>>.value(const Ok<Eligibility>(_allowed));
    });
    final viewModel = make();

    final stale = viewModel.load();
    await viewModel.load();
    first.complete(const Ok<Eligibility>(_practiceOnly));
    await stale;

    expect(access(viewModel), RealMoneyAccess.open);
    expect(session.isRealMoneyEligible, isTrue);
  });

  test('closed before it is ready, it reads nothing', () {
    make()
      ..onClose()
      ..onReady();

    verifyNever(() => eligibility.check());
  });
}

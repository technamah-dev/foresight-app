import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/app/widgets/state_views.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/security/app_lock_service.dart';
import 'package:foresight/core/security/biometric_service.dart';
import 'package:foresight/core/services/dialog_service.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/core/services/privacy_policy_service.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:foresight/core/services/theme_service.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/models/account.dart';
import 'package:foresight/data/repositories/account_repository.dart';
import 'package:foresight/domain/real_money_gate.dart';
import 'package:foresight/modules/profile/profile_binding.dart';
import 'package:foresight/modules/profile/profile_view.dart';
import 'package:foresight/modules/profile/profile_view_model.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/fake_app_lock_service.dart';
import '../../helpers/fake_biometric_service.dart';
import '../../helpers/fake_dialog_service.dart';
import '../../helpers/fake_navigation_service.dart';
import '../../helpers/fake_secure_storage_service.dart';
import '../../helpers/fake_session_manager.dart';
import '../../helpers/real_money_gate.dart';
import '../../helpers/screen_harness.dart';

class _Account extends Mock implements AccountRepository;

Account _sample({
  String? name = 'Sample Trader',
  String? email = 'sample@example.com',
  bool isPro = false,
}) => Account(
  id: 'acc_sample',
  region: 'US',
  isPro: isPro,
  disclosures: const Disclosures(currentVersion: 'v1', acceptedVersion: 'v1'),
  displayName: name,
  email: email,
);

void main() {
  late _Account account;
  late FakeSessionManager session;
  late FakeAppLockService appLock;
  late FakeBiometricService biometrics;
  late FakeNavigationService navigation;
  late FakeDialogService dialog;
  late FakeSecureStorageService storage;
  late StoredThemeService theme;

  setUp(() {
    account = _Account();
    session = FakeSessionManager(isAuthenticated: true);
    appLock = FakeAppLockService(isEnabled: false);
    biometrics = FakeBiometricService();
    navigation = FakeNavigationService();
    dialog = FakeDialogService();
    storage = FakeSecureStorageService();
    theme = StoredThemeService(storage: storage);
    when(() => account.me()).thenAnswer((_) async => Ok<Account>(_sample()));
  });

  tearDown(Get.reset);

  Future<ProfileViewModel> open(
    WidgetTester tester, {
    RealMoneyGate? gate,
    double textScale = 1,
  }) async {
    final viewModel = Get.put<ProfileViewModel>(
      ProfileViewModel(
        account: account,
        session: session,
        appLock: appLock,
        biometrics: biometrics,
        navigation: navigation,
        privacyPolicy: PrivacyPolicyService(dialog: dialog, url: ''),
        dialog: dialog,
        gate: gate ?? realMoneyGate(flag: false),
        theme: theme,
      ),
    );
    await pumpScreen(tester, const ProfileView(), textScale: textScale);
    await tester.pump();
    return viewModel;
  }

  Future<void> reveal(WidgetTester tester, Finder finder) =>
      tester.scrollUntilVisible(
        finder,
        120,
        scrollable: find.byType(Scrollable).first,
      );

  testWidgets('shows who the user is, Pro, the links and sign out', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await open(tester);

    expect(find.text('Profile and settings'), findsOneWidget);
    expect(find.text('Sample Trader'), findsOneWidget);
    expect(find.text('sample@example.com\nRegion: US'), findsOneWidget);
    expect(find.text('Get Pro'), findsOneWidget);
    expect(find.text('Alerts'), findsOneWidget);
    expect(find.text('Invite friends'), findsOneWidget);
    expect(find.text('Session reminders'), findsOneWidget);
    await reveal(tester, find.text('App lock'));
    expect(find.byType(SwitchListTile), findsOneWidget);
    await reveal(tester, find.text('Delete account'));
    expect(find.text('Sign out'), findsOneWidget);
    expect(find.text('Sign out of all devices'), findsOneWidget);
    await expectAccessibleScreen(tester);
    handle.dispose();
  });

  for (final scale in <double>[1, 2]) {
    testWidgets('the theme row shows the choice and changes it at ${scale}x '
        'text', (tester) async {
      final handle = tester.ensureSemantics();
      await open(tester, textScale: scale);
      final row = find.text('Theme');
      await reveal(tester, row);
      await tester.pumpAndSettle();
      expect(find.text('Same as phone'), findsOneWidget);
      await expectAccessibleScreen(tester);

      dialog.chooseAnswer = ThemeChoice.dark;
      await tester.tap(row);
      await tester.pump();

      expect(dialog.choices.single.selected, ThemeChoice.system);
      expect(find.text('Dark'), findsOneWidget);
      expect(theme.choice.value, ThemeChoice.dark);
      handle.dispose();
    });
  }

  testWidgets('the privacy policy is reachable from Profile at 200% text', (
    tester,
  ) async {
    await open(tester, textScale: 2);
    final policy = find.text('Privacy policy');
    await reveal(tester, policy);
    await tester.pumpAndSettle();
    await expectAccessibleScreen(tester);
    await tester.tap(policy);
    expect(dialog.messages, ['privacy.unavailable']);
    expect(navigation.calls, isEmpty);
  });

  testWidgets('other sessions is accessible at double text size', (
    tester,
  ) async {
    when(account.otherSessions).thenAnswer((_) async => const Ok(0));
    await open(tester, textScale: 2);
    final row = find.text('Other sessions');
    await reveal(tester, row);
    await tester.pumpAndSettle();
    await expectAccessibleScreen(tester);
    await tester.tap(row);
    await tester.pump();
    expect(dialog.messages, ['profile.sessions_none']);
  });

  testWidgets('Pro on, no name and no contact', (tester) async {
    when(() => account.me()).thenAnswer(
      (_) async => Ok<Account>(_sample(name: null, email: null, isPro: true)),
    );
    biometrics.available = false;
    await open(tester);

    expect(find.text('Add your name'), findsOneWidget);
    expect(find.text('Region: US'), findsOneWidget);
    expect(find.text('Pro is on'), findsOneWidget);
    expect(find.text('Get Pro'), findsNothing);
    await reveal(tester, find.text('Delete account'));
    expect(find.text('App lock'), findsNothing);
  });

  testWidgets('every row does its job', (tester) async {
    dialog.promptAnswer = 'Sample Renamed';
    when(() => account.updateDisplayName('Sample Renamed'))
        .thenAnswer((_) async => Ok<Account>(_sample(name: 'Sample Renamed')));
    await open(tester);

    await tester.tap(find.byTooltip('Edit your name'));
    await tester.pump();
    expect(find.text('Sample Renamed'), findsOneWidget);

    for (final row in <String>[
      'Get Pro',
      'Alerts',
      'Invite friends',
      'Session reminders',
    ]) {
      await tester.tap(find.text(row));
    }
    await reveal(tester, find.text('App lock'));
    await tester.tap(find.text('App lock'));
    await tester.pump();
    expect(appLock.setEnabledCalls, <bool>[true]);

    await reveal(tester, find.text('Delete account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete account'));
    await tester.tap(find.text('Sign out of all devices'));
    await tester.pump();

    expect(navigation.calls.map((call) => call.route), <String>[
      Routes.pro,
      Routes.alerts,
      Routes.referral,
      Routes.limits,
      Routes.accountDeletion,
      Routes.welcome,
    ]);
    expect(session.signOuts, <bool>[true]);
  });

  testWidgets('with real money closed, no real-money account', (tester) async {
    await open(tester);

    await reveal(tester, find.text('Session reminders'));

    expect(find.text('Real-money account'), findsNothing);
  });

  testWidgets('with real money open, Real-money account opens the hub', (
    tester,
  ) async {
    await open(tester, gate: realMoneyGate());

    await reveal(tester, find.text('Real-money account'));
    await tester.tap(find.text('Real-money account'));

    expect(navigation.calls.single.route, Routes.realMoney);
  });

  testWidgets('signing out of this device', (tester) async {
    await open(tester);
    await reveal(tester, find.text('Sign out'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign out'));
    await tester.pump();

    expect(session.signOuts, <bool>[false]);
  });

  testWidgets('the bottom bar switches tabs', (tester) async {
    await open(tester);

    await tester.tap(find.text('Markets'));
    await tester.pump();

    expect(navigation.calls.single.route, Routes.markets);
  });

  testWidgets('a failure offers a retry', (tester) async {
    when(() => account.me())
        .thenAnswer((_) async => const Err<Account>(NetworkFailure()));
    await open(tester);
    expect(find.byType(ErrorView), findsOneWidget);

    when(() => account.me()).thenAnswer((_) async => Ok<Account>(_sample()));
    await tester.tap(find.text('Try again'));
    await tester.pump();

    expect(find.text('Sample Trader'), findsOneWidget);
  });

  testWidgets('loading shows the loading view', (tester) async {
    final answer = Completer<Result<Account>>();
    when(() => account.me()).thenAnswer((_) => answer.future);
    await open(tester);

    expect(find.byType(LoadingView), findsOneWidget);
    answer.complete(Ok<Account>(_sample()));
    await tester.pump();
    expect(find.text('Sample Trader'), findsOneWidget);
  });

  testWidgets('fits at 200% text', (tester) async {
    await open(tester, textScale: 2);

    await reveal(tester, find.text('Delete account'));

    expect(tester.takeException(), isNull);
  });

  testWidgets('ProfileBinding registers the view model', (tester) async {
    Get
      ..put<AccountRepository>(account)
      ..put<SessionManager>(session)
      ..put<AppLockService>(appLock)
      ..put<BiometricService>(biometrics)
      ..put<NavigationService>(navigation)
      ..put<DialogService>(dialog)
      ..put<RealMoneyGate>(realMoneyGate(flag: false))
      ..put<ThemeService>(theme);
    ProfileBinding().dependencies();

    expect(Get.find<ProfileViewModel>().busy.value, isFalse);
  });
}

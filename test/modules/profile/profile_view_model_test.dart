import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/app/widgets/app_navigation_bar.dart';
import 'package:foresight/core/errors/app_exception.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/security/biometric_service.dart';
import 'package:foresight/core/security/secure_storage_service.dart';
import 'package:foresight/core/services/privacy_policy_service.dart';
import 'package:foresight/core/services/theme_service.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/account.dart';
import 'package:foresight/data/repositories/account_repository.dart';
import 'package:foresight/domain/real_money_gate.dart';
import 'package:foresight/modules/pro/paywall_source.dart';
import 'package:foresight/modules/profile/profile_view_model.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/fake_app_lock_service.dart';
import '../../helpers/fake_biometric_service.dart';
import '../../helpers/fake_dialog_service.dart';
import '../../helpers/fake_navigation_service.dart';
import '../../helpers/fake_secure_storage_service.dart';
import '../../helpers/fake_session_manager.dart';
import '../../helpers/real_money_gate.dart';

class _Account extends Mock implements AccountRepository;

const _disclosures = Disclosures(currentVersion: 'v1', acceptedVersion: 'v1');

Account _sample({String? name = 'Sample Trader', bool isPro = false}) =>
    Account(
      id: 'acc_sample',
      region: 'US',
      isPro: isPro,
      disclosures: _disclosures,
      displayName: name,
      email: 'sample@example.com',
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

  ProfileViewModel make({RealMoneyGate? gate}) => ProfileViewModel(
    account: account,
    session: session,
    appLock: appLock,
    biometrics: biometrics,
    navigation: navigation,
    privacyPolicy: PrivacyPolicyService(dialog: dialog),
    dialog: dialog,
    gate: gate ?? realMoneyGate(flag: false),
    theme: theme,
  );

  Future<ProfileViewModel> ready() async {
    final viewModel = make()..onReady();
    await pumpEventQueue();
    return viewModel;
  }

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

  group('theme', () {
    test('offers the three choices with the current one selected', () async {
      final viewModel = make();
      await theme.set(ThemeChoice.light);

      await viewModel.chooseTheme();

      expect(dialog.choices.single.titleKey, 'profile.theme');
      expect(dialog.choices.single.options, ThemeChoice.values);
      expect(dialog.choices.single.selected, ThemeChoice.light);
    });

    test('the choice applies at once and is saved', () async {
      final viewModel = make();
      dialog.chooseAnswer = ThemeChoice.dark;

      await viewModel.chooseTheme();

      expect(viewModel.theme.value, ThemeChoice.dark);
      expect(storage.values[SecureKey.themeChoice], 'dark');
    });

    test('closing the dialog keeps the theme', () async {
      final viewModel = make();
      await theme.set(ThemeChoice.light);
      dialog.chooseAnswer = null;

      await viewModel.chooseTheme();

      expect(viewModel.theme.value, ThemeChoice.light);
    });

    test('every choice has a label', () {
      expect(ThemeChoice.values.map(ProfileViewModel.themeLabelKey), <String>[
        'profile.theme_system',
        'profile.theme_light',
        'profile.theme_dark',
      ]);
    });
  });

  group('load', () {
    test('shows the account and whether the app lock can be used', () async {
      final viewModel = await ready();

      expect(viewModel.state.value, isA<ViewData<Account>>());
      expect(viewModel.appLockAvailable.value, isTrue);
      expect(viewModel.appLockOn.value, isFalse);
    });

    test('a failure can be retried', () async {
      when(() => account.me())
          .thenAnswer((_) async => const Err<Account>(NetworkFailure()));
      final viewModel = await ready();
      expect(viewModel.state.value, isA<ViewFailure<Account>>());

      when(() => account.me()).thenAnswer((_) async => Ok<Account>(_sample()));
      await viewModel.load();

      expect(viewModel.state.value, isA<ViewData<Account>>());
    });

    test('without biometrics the switch stays hidden', () async {
      biometrics.available = false;

      final viewModel = await ready();

      expect(viewModel.appLockAvailable.value, isFalse);
    });

    test('a closed screen ignores late answers', () async {
      final answer = Completer<Result<Account>>();
      when(() => account.me()).thenAnswer((_) => answer.future);
      final viewModel = make()
        ..onReady()
        ..onClose();
      answer.complete(Ok<Account>(_sample()));
      await pumpEventQueue();

      expect(viewModel.state.value, isA<ViewLoading<Account>>());
      expect(viewModel.appLockAvailable.value, isFalse);
    });

    test('closed before it was ready, it reads nothing', () async {
      make()
        ..onClose()
        ..onReady();
      await pumpEventQueue();

      verifyNever(() => account.me());
      expect(biometrics.isAvailableCalls, 0);
    });
  });

  group('editName', () {
    test('prompts with the name, saves the trimmed one, says so', () async {
      dialog.promptAnswer = '  Sample Renamed ';
      when(
        () => account.updateDisplayName('Sample Renamed'),
      ).thenAnswer((_) async => Ok<Account>(_sample(name: 'Sample Renamed')));
      final viewModel = await ready();

      await viewModel.editName();

      final prompt = dialog.prompts.single;
      expect(prompt.initial, 'Sample Trader');
      expect(prompt.maxLength, DisplayName.maxLength);
      expect(
        (viewModel.state.value as ViewData<Account>).data.displayName,
        'Sample Renamed',
      );
      expect(dialog.messages, <String>['profile.name_saved']);
      expect(viewModel.busy.value, isFalse);
    });

    test('a nameless account starts from an empty field', () async {
      when(() => account.me())
          .thenAnswer((_) async => Ok<Account>(_sample(name: null)));
      final viewModel = await ready();

      await viewModel.editName();

      expect(dialog.prompts.single.initial, '');
    });

    test('cancelled, unchanged or invalid: nothing is sent', () async {
      final viewModel = await ready();

      await viewModel.editName();
      dialog.promptAnswer = ' Sample Trader ';
      await viewModel.editName();
      dialog.promptAnswer = 'x';
      await viewModel.editName();

      verifyNever(() => account.updateDisplayName(any()));
      expect(dialog.messages, <String>['profile.name_invalid']);
    });

    test('a refused name shows why, and keeps the old one', () async {
      dialog.promptAnswer = 'Sample Renamed';
      when(() => account.updateDisplayName(any())).thenAnswer(
        (_) async => Err<Account>(RefusedFailure(Refusal.invalidDisplayName)),
      );
      final viewModel = await ready();

      await viewModel.editName();

      expect(dialog.messages, <String>['failure.invalid_display_name']);
      expect(
        (viewModel.state.value as ViewData<Account>).data.displayName,
        'Sample Trader',
      );
      expect(viewModel.busy.value, isFalse);
    });

    test('nothing to edit before the account is shown', () async {
      final viewModel = make();

      await viewModel.editName();

      expect(dialog.prompts, isEmpty);
    });

    test('a screen closed while saving changes nothing more', () async {
      dialog.promptAnswer = 'Sample Renamed';
      final answer = Completer<Result<Account>>();
      when(() => account.updateDisplayName(any()))
          .thenAnswer((_) => answer.future);
      final viewModel = await ready();

      final saving = viewModel.editName();
      viewModel.onClose();
      answer.complete(Ok<Account>(_sample(name: 'Sample Renamed')));
      await saving;

      expect(dialog.messages, isEmpty);
    });
  });

  group('setAppLock', () {
    test('turns on after the check', () async {
      final viewModel = await ready();

      await viewModel.setAppLock(enabled: true);

      expect(biometrics.reasons, <BiometricReason>[
        BiometricReason.sensitiveAction,
      ]);
      expect(appLock.setEnabledCalls, <bool>[true]);
      expect(viewModel.appLockOn.value, isTrue);
      expect(viewModel.busy.value, isFalse);
    });

    test('turning off needs the check too', () async {
      appLock.isEnabled = true;
      biometrics.results.add(BiometricResult.cancelled);
      final viewModel = await ready();

      await viewModel.setAppLock(enabled: false);

      expect(appLock.setEnabledCalls, isEmpty);
      expect(viewModel.appLockOn.value, isTrue);
    });

    test('locked out or failed: says so, changes nothing', () async {
      biometrics.results.addAll(<BiometricResult>[
        BiometricResult.lockedOut,
        BiometricResult.failed,
      ]);
      final viewModel = await ready();

      await viewModel.setAppLock(enabled: true);
      await viewModel.setAppLock(enabled: true);

      expect(dialog.messages, <String>[
        'app_lock.locked_out',
        'app_lock.failed',
      ]);
      expect(appLock.setEnabledCalls, isEmpty);
    });

    test('a device that can no longer check: off, and hidden', () async {
      appLock.isEnabled = true;
      biometrics.results.addAll(<BiometricResult>[
        BiometricResult.unavailable,
        BiometricResult.unavailable,
      ]);
      final viewModel = await ready();

      await viewModel.setAppLock(enabled: true);
      expect(appLock.setEnabledCalls, isEmpty);
      await viewModel.setAppLock(enabled: false);

      expect(appLock.setEnabledCalls, <bool>[false]);
      expect(viewModel.appLockOn.value, isFalse);
      expect(viewModel.appLockAvailable.value, isFalse);
    });

    test('the same value, or while busy, asks nothing', () async {
      final viewModel = await ready();

      await viewModel.setAppLock(enabled: false);
      viewModel.busy.value = true;
      await viewModel.setAppLock(enabled: true);

      expect(biometrics.reasons, isEmpty);
    });

    test('a screen closed during the check changes nothing', () async {
      final viewModel = await ready();
      final changing = viewModel.setAppLock(enabled: true);
      viewModel.onClose();
      await changing;

      expect(appLock.setEnabledCalls, isEmpty);
    });
  });

  group('links', () {
    test('Pro bought on the paywall shows on return', () async {
      final viewModel = await ready();
      when(() => account.me())
          .thenAnswer((_) async => Ok<Account>(_sample(isPro: true)));

      await viewModel.openPro();

      expect(
        viewModel.state.value,
        isA<ViewData<Account>>().having(
          (shown) => shown.data.isPro,
          'isPro',
          isTrue,
        ),
      );
      expect(navigation.calls.single.arguments, PaywallSource.profile);
    });

    test('closed while the paywall is open, it reads nothing', () async {
      final viewModel = await ready();
      clearInteractions(account);

      final opening = viewModel.openPro();
      viewModel.onClose();
      await opening;

      verifyNever(() => account.me());
    });

    test('each opens its screen; Pro says where it came from', () async {
      final viewModel = await ready();

      viewModel
        ..openAlerts()
        ..openInvite()
        ..openLimits();
      await viewModel.openPro();
      viewModel
        ..openAccountDeletion()
        ..selectTab(AppTab.markets);

      expect(
        navigation.calls.map((call) => (call.method, call.route)),
        <(String, String?)>[
          ('toNamed', Routes.alerts),
          ('toNamed', Routes.referral),
          ('toNamed', Routes.limits),
          ('toNamed', Routes.pro),
          ('toNamed', Routes.accountDeletion),
          ('offAllNamed', Routes.markets),
        ],
      );
      expect(navigation.calls[3].arguments, PaywallSource.profile);
    });
  });

  test('the real-money account shows only while real money is open, and '
      'opens the hub', () {
    expect(make().showsRealMoney, isFalse);
    expect(make(gate: realMoneyGate(eligible: false)).showsRealMoney, isFalse);

    final viewModel = make(gate: realMoneyGate())..openRealMoney();

    expect(viewModel.showsRealMoney, isTrue);
    expect(navigation.calls.single.route, Routes.realMoney);
  });

  group('other sessions', () {
    test('none and cancellation keep the session intact', () async {
      final model = await ready();
      when(account.otherSessions).thenAnswer((_) async => const Ok(0));
      await model.reviewSessions();
      expect(dialog.messages, ['profile.sessions_none']);
      expect(dialog.confirms, isEmpty);
      when(account.otherSessions).thenAnswer((_) async => const Ok(1));
      dialog.confirmAnswer = false;
      await model.reviewSessions();
      expect(dialog.confirms.single.messageKey, 'profile.sessions_one');
      verifyNever(account.endOtherSessions);
      expect(session.signOuts, isEmpty);
    });
    test(
      'checks fresh counts and allows retry after a failed revoke',
      () async {
        final model = await ready();
        when(account.otherSessions).thenAnswer((_) async => const Ok(3));
        when(account.endOtherSessions)
            .thenAnswer((_) async => const Err<void>(NetworkFailure()));
        await model.reviewSessions();
        expect(dialog.messages, [const NetworkFailure().messageKey]);
        expect(model.busy.value, isFalse);
        when(account.endOtherSessions)
            .thenAnswer((_) async => const Ok<void>(null));
        await Future.wait([model.reviewSessions(), model.reviewSessions()]);
        verify(account.otherSessions).called(2);
        verify(account.endOtherSessions).called(2);
        expect(dialog.messages.last, 'profile.sessions_ended');
        expect(session.signOuts, isEmpty);
        expect(navigation.calls, isEmpty);
      },
    );
    test('a failed count or session change never starts revocation', () async {
      final model = await ready();
      when(account.otherSessions)
          .thenAnswer((_) async => const Err<int>(NetworkFailure()));
      await model.reviewSessions();
      expect(dialog.messages, [const NetworkFailure().messageKey]);
      final pending = Completer<Result<int>>();
      when(account.otherSessions).thenAnswer((_) => pending.future);
      final work = model.reviewSessions();
      session.sessionGeneration++;
      pending.complete(const Ok(2));
      await work;
      expect(dialog.confirms, isEmpty);
      verifyNever(account.endOtherSessions);
      expect(model.busy.value, isFalse);
    });
  });

  group('signOut', () {
    test('confirmed: signs out here, then Welcome', () async {
      final viewModel = await ready();

      await viewModel.signOut();

      expect(dialog.confirms.single.confirmKey, 'common.sign_out');
      expect(dialog.confirms.single.destructive, isTrue);
      expect(session.signOuts, <bool>[false]);
      expect(navigation.calls.last.route, Routes.welcome);
      expect(navigation.calls.last.method, 'offAllNamed');
    });

    test('everywhere asks with its own words and ends all sessions', () async {
      final viewModel = await ready();

      await viewModel.signOut(everywhere: true);

      expect(dialog.confirms.single.titleKey, 'profile.sign_out_all_title');
      expect(session.signOuts, <bool>[true]);
    });

    test('declined, busy or closed: stays signed in', () async {
      dialog.confirmAnswer = false;
      final viewModel = await ready();
      await viewModel.signOut();

      viewModel.busy.value = true;
      await viewModel.signOut();
      viewModel.busy.value = false;

      dialog.confirmAnswer = true;
      viewModel.onClose();
      await viewModel.signOut();

      expect(dialog.confirms, hasLength(2));
      expect(session.signOuts, isEmpty);
      expect(navigation.calls, isEmpty);
    });
  });

  test('PaywallSource has the analytics names', () {
    expect(PaywallSource.values.map((source) => source.wire), <String>[
      'home_banner',
      'brief_teaser',
      'custom_alert',
      'profile',
    ]);
  });
}

import 'dart:async';

import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/app/widgets/app_navigation_bar.dart';
import 'package:foresight/core/security/app_lock_service.dart';
import 'package:foresight/core/security/biometric_service.dart';
import 'package:foresight/core/services/dialog_service.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/core/services/privacy_policy_service.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:foresight/core/services/theme_service.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/account.dart';
import 'package:foresight/data/repositories/account_repository.dart';
import 'package:foresight/domain/real_money_gate.dart';
import 'package:foresight/modules/pro/paywall_source.dart';
import 'package:get/get.dart';

/// Profile and settings, a tab (Sprint 5 spec §4): who the user is, Pro, the
/// links to alerts, invites, reminders and account deletion, the app lock,
/// the theme (Sprint 24) and signing out.
class ProfileViewModel extends GetxController {
  ProfileViewModel({
    required this._account,
    required this._session,
    required this._appLock,
    required this._biometrics,
    required this._navigation,
    required this._privacyPolicy,
    required this._dialog,
    required this._gate,
    required this._theme,
  });

  final AccountRepository _account;
  final SessionManager _session;
  final AppLockService _appLock;
  final BiometricService _biometrics;
  final NavigationService _navigation;
  final PrivacyPolicyService _privacyPolicy;
  final DialogService _dialog;
  final RealMoneyGate _gate;
  final ThemeService _theme;

  /// The theme picked here; the app applies it at once.
  Rx<ThemeChoice> get theme => _theme.choice;

  /// The choices in the order shown, with their translation keys.
  static const List<(ThemeChoice, String)> themeOptions =
      <(ThemeChoice, String)>[
        (ThemeChoice.system, 'profile.theme_system'),
        (ThemeChoice.light, 'profile.theme_light'),
        (ThemeChoice.dark, 'profile.theme_dark'),
      ];

  static String themeLabelKey(ThemeChoice choice) =>
      themeOptions.firstWhere((option) => option.$1 == choice).$2;

  /// Asks which theme to use and applies the answer.
  Future<void> chooseTheme() async {
    final picked = await _dialog.choose<ThemeChoice>(
      titleKey: 'profile.theme',
      options: themeOptions,
      selected: _theme.choice.value,
    );
    if (_closed || picked == null) return;
    await _theme.set(picked);
  }

  final Rx<ViewState<Account>> state = Rx<ViewState<Account>>(
    const ViewLoading<Account>(),
  );

  /// The app lock switch shows only where biometrics or a passcode exist.
  final RxBool appLockAvailable = false.obs;
  final RxBool appLockOn = false.obs;

  /// Saving the name or signing out: the buttons wait.
  final RxBool busy = false.obs;

  var _closed = false;
  var _generation = 0;

  @override
  void onReady() {
    super.onReady();
    if (_closed) return;
    unawaited(load());
    unawaited(_readAppLock());
  }

  @override
  void onClose() {
    _closed = true;
    super.onClose();
  }

  Future<void> load() async {
    final generation = ++_generation;
    state.value = const ViewLoading<Account>();
    final result = await _account.me();
    if (_closed || generation != _generation) return;
    state.value = switch (result) {
      Ok(:final value) => ViewData<Account>(value),
      Err(:final failure) => ViewFailure<Account>(failure),
    };
  }

  Future<void> _readAppLock() async {
    final available = await _biometrics.isAvailable();
    if (_closed) return;
    appLockAvailable.value = available ?? false;
    appLockOn.value = _appLock.isEnabled;
  }

  Future<void> editName() async {
    final account = switch (state.value) {
      ViewData(:final data) => data,
      _ => null,
    };
    if (account == null || busy.value) return;
    final input = await _dialog.prompt(
      titleKey: 'profile.name_title',
      labelKey: 'profile.name_label',
      initial: account.displayName ?? '',
      maxLength: DisplayName.maxLength,
      confirmKey: 'common.save',
    );
    if (input == null || _closed) return;
    final name = DisplayName.normalize(input);
    if (name == null) {
      _dialog.showMessage('profile.name_invalid');
      return;
    }
    if (name == account.displayName) return;
    busy.value = true;
    final result = await _account.updateDisplayName(name);
    if (_closed) return;
    busy.value = false;
    switch (result) {
      case Ok(:final value):
        _generation++;
        state.value = ViewData<Account>(value);
        _dialog.showMessage('profile.name_saved');
      case Err(:final failure):
        _dialog.showMessage(failure.messageKey);
    }
  }

  /// Either way needs the fingerprint, face or passcode first, so someone
  /// holding the unlocked phone cannot turn the lock off.
  Future<void> setAppLock({required bool enabled}) async {
    if (busy.value || enabled == appLockOn.value) return;
    busy.value = true;
    final result = await _biometrics.authenticate(
      BiometricReason.sensitiveAction,
    );
    if (_closed) return;
    switch (result) {
      case BiometricResult.success:
        await _appLock.setEnabled(enabled: enabled);
      case BiometricResult.unavailable:
        // The device can no longer check, so the lock could never open.
        if (!enabled) await _appLock.setEnabled(enabled: false);
        appLockAvailable.value = false;
      case BiometricResult.lockedOut:
        _dialog.showMessage('app_lock.locked_out');
      case BiometricResult.failed:
        _dialog.showMessage('app_lock.failed');
      case BiometricResult.cancelled:
        break;
    }
    if (_closed) return;
    busy.value = false;
    appLockOn.value = _appLock.isEnabled;
  }

  void openPrivacyPolicy() => unawaited(_privacyPolicy.open());

  void openAlerts() => unawaited(_navigation.toNamed(Routes.alerts));

  void openInvite() => unawaited(_navigation.toNamed(Routes.referral));

  void openLimits() => unawaited(_navigation.toNamed(Routes.limits));

  /// Phase 2: the real-money account shows only while real money is open.
  bool get showsRealMoney => _gate.isOpen;

  /// The real-money hub (Phase 2).
  void openRealMoney() => unawaited(_navigation.toNamed(Routes.realMoney));

  /// The paywall. The account is read again on return, so Pro bought there
  /// shows here.
  Future<void> openPro() async {
    await _navigation.toNamed(Routes.pro, arguments: PaywallSource.profile);
    if (_closed) return;
    final generation = ++_generation;
    final result = await _account.me();
    if (_closed || generation != _generation) return;
    if (result case Ok(:final value)) state.value = ViewData<Account>(value);
  }

  void openAccountDeletion() =>
      unawaited(_navigation.toNamed(Routes.accountDeletion));

  /// Always check before prompting, since a sign-in elsewhere can change
  /// the count without a profile update.
  Future<void> reviewSessions() async {
    if (_closed || busy.value || !_session.isAuthenticated) return;
    final generation = _session.sessionGeneration;
    bool stale() =>
        _closed ||
        !_session.isAuthenticated ||
        generation != _session.sessionGeneration;
    busy.value = true;
    try {
      final result = await _account.otherSessions();
      if (stale()) return;
      switch (result) {
        case Err(:final failure):
          _dialog.showMessage(failure.messageKey);
        case Ok(:final value):
          if (value == 0) {
            _dialog.showMessage('profile.sessions_none');
            return;
          }
          final confirmed = await _dialog.confirm(
            titleKey: 'profile.sessions_title',
            messageKey: value == 1
                ? 'profile.sessions_one'
                : 'profile.sessions_many',
            messageParams: {'count': value.toString()},
            confirmKey: 'profile.sessions_end',
            destructive: true,
          );
          if (!confirmed || stale()) return;
          final ended = await _account.endOtherSessions();
          if (stale()) return;
          _dialog.showMessage(switch (ended) {
            Ok() => 'profile.sessions_ended',
            Err(:final failure) => failure.messageKey,
          });
      }
    } finally {
      if (!_closed) busy.value = false;
    }
  }

  /// Asks first; [everywhere] also ends the sessions on other devices.
  Future<void> signOut({bool everywhere = false}) async {
    if (busy.value) return;
    final confirmed = await _dialog.confirm(
      titleKey: everywhere
          ? 'profile.sign_out_all_title'
          : 'profile.sign_out_title',
      messageKey: everywhere
          ? 'profile.sign_out_all_message'
          : 'profile.sign_out_message',
      confirmKey: everywhere ? 'profile.sign_out_all' : 'common.sign_out',
      destructive: true,
    );
    if (!confirmed || _closed) return;
    busy.value = true;
    await _session.signOut(allDevices: everywhere);
    // Sign-out always ends the session here, whatever the server said.
    unawaited(_navigation.offAllNamed(Routes.welcome));
  }

  void selectTab(AppTab tab) => unawaited(_navigation.offAllNamed(tab.route));
}

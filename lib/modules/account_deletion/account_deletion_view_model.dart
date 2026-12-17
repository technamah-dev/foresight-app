import 'dart:async';

import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/core/security/biometric_service.dart';
import 'package:foresight/core/services/analytics_service.dart';
import 'package:foresight/core/services/dialog_service.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/repositories/account_repository.dart';
import 'package:get/get.dart';

/// Deletes the account after the user ticks "I understand", confirms, and
/// passes the biometric or device-passcode check (build prompt §9).
// TODO(backend): server step-up (a fresh code) before deletion, together
// with contact-detail changes; it needs a backend contract.
class AccountDeletionViewModel extends GetxController {
  AccountDeletionViewModel({
    required this._account,
    required this._biometrics,
    required this._navigation,
    required this._dialog,
    required this._analytics,
  });

  final AccountRepository _account;
  final BiometricService _biometrics;
  final NavigationService _navigation;
  final DialogService _dialog;
  final AnalyticsService _analytics;

  final RxBool understood = false.obs;
  final Rx<ViewState<void>> state = Rx<ViewState<void>>(const ViewIdle<void>());

  bool get deleting => state.value is ViewLoading<void>;

  bool get canDelete => understood.value && !deleting;

  Future<void> delete() async {
    if (isClosed || !canDelete) return;
    // Reserve the action before either asynchronous confirmation.
    state.value = const ViewLoading<void>();
    final confirmed = await _dialog.confirm(
      titleKey: 'account_deletion.confirm_title',
      messageKey: 'account_deletion.confirm_message',
      confirmKey: 'account_deletion.confirm',
      destructive: true,
    );
    if (isClosed) return;
    if (!confirmed || !await _verifyUser()) {
      state.value = const ViewIdle<void>();
      return;
    }
    if (isClosed) return;
    switch (await _account.deleteAccount()) {
      case Ok():
        _analytics.track(const AccountDeleted());
        // The future of offAllNamed completes only when Welcome is popped.
        unawaited(_navigation.offAllNamed(Routes.welcome));
        _dialog.showMessage('account_deletion.done');
      case Err(:final failure):
        state.value = ViewFailure<void>(failure);
    }
  }

  /// A device without a passcode cannot check; the confirmation stands.
  Future<bool> _verifyUser() async {
    switch (await _biometrics.authenticate(BiometricReason.sensitiveAction)) {
      case BiometricResult.success || BiometricResult.unavailable:
        return true;
      case BiometricResult.cancelled:
        return false;
      case BiometricResult.lockedOut:
        _dialog.showMessage('app_lock.locked_out');
        return false;
      case BiometricResult.failed:
        _dialog.showMessage('app_lock.failed');
        return false;
    }
  }
}

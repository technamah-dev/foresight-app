import 'dart:async';

import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/core/services/analytics_service.dart';
import 'package:foresight/core/services/dialog_service.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/repositories/account_repository.dart';
import 'package:foresight/data/repositories/eligibility_repository.dart';
import 'package:get/get.dart';

/// What the server allows in the user's region.
enum RegionStatus {
  /// Nothing, not even practice.
  blocked,

  /// Practice with points only.
  practiceOnly,

  /// Real money is allowed; Phase 1 still trades points only.
  realMoney,
}

class RegionCheckViewModel extends GetxController {
  RegionCheckViewModel({
    required this._eligibility,
    required this._account,
    required this._session,
    required this._navigation,
    required this._dialog,
    required this._analytics,
  });

  final EligibilityRepository _eligibility;
  final AccountRepository _account;
  final SessionManager _session;
  final NavigationService _navigation;
  final DialogService _dialog;
  final AnalyticsService _analytics;

  final Rx<ViewState<RegionStatus>> state = Rx<ViewState<RegionStatus>>(
    const ViewLoading<RegionStatus>(),
  );
  final RxBool notifyRequested = false.obs;
  final RxBool notifying = false.obs;

  @override
  void onReady() {
    super.onReady();
    unawaited(load());
  }

  Future<void> load() async {
    state.value = const ViewLoading<RegionStatus>();
    switch (await _eligibility.check()) {
      case Ok(:final value):
        _analytics.track(
          RegionChecked(
            practiceAllowed: value.practiceAllowed,
            realMoneyAllowed: value.realMoneyAllowed,
          ),
        );
        state.value = ViewData<RegionStatus>(switch (value) {
          _ when !value.practiceAllowed => RegionStatus.blocked,
          _ when value.realMoneyAllowed => RegionStatus.realMoney,
          _ => RegionStatus.practiceOnly,
        });
      case Err(:final failure):
        state.value = ViewFailure<RegionStatus>(failure);
    }
  }

  Future<void> notifyMe() async {
    if (notifying.value || notifyRequested.value) return;
    notifying.value = true;
    switch (await _account.requestRealMoneyNotification()) {
      case Ok():
        notifyRequested.value = true;
        _analytics.track(const RealMoneyNotifyRequested());
        _dialog.showMessage('region_check.notify_done');
      case Err(:final failure):
        _dialog.showMessage(failure.messageKey);
    }
    notifying.value = false;
  }

  void continueToAgeRisk() => unawaited(_navigation.toNamed(Routes.ageRisk));

  void deleteAccount() =>
      unawaited(_navigation.toNamed(Routes.accountDeletion));

  Future<void> signOut() async {
    await _session.signOut();
    unawaited(_navigation.offAllNamed(Routes.welcome));
  }
}

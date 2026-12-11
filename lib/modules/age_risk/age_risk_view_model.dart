import 'dart:async';

import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/services/analytics_service.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/validators.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/app_config.dart';
import 'package:foresight/data/repositories/account_repository.dart';
import 'package:foresight/data/repositories/config_repository.dart';
import 'package:foresight/data/repositories/eligibility_repository.dart';
import 'package:foresight/domain/onboarding_flow.dart';
import 'package:get/get.dart';

/// The server's legal texts and the minimum age for the user's region.
typedef AgeRiskContent = ({LegalDisclosures disclosures, int minimumAge});

/// The age gate and the risk disclosure. Saves the date of birth, then the
/// acceptance, then completes onboarding.
class AgeRiskViewModel extends GetxController {
  AgeRiskViewModel({
    required this._config,
    required this._eligibility,
    required this._account,
    required this._flow,
    required this._navigation,
    required this._analytics,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  /// Oldest date of birth the picker offers.
  static const int maximumAgeYears = 120;

  final ConfigRepository _config;
  final EligibilityRepository _eligibility;
  final AccountRepository _account;
  final OnboardingFlow _flow;
  final NavigationService _navigation;
  final AnalyticsService _analytics;
  final DateTime Function() _now;

  final Rx<ViewState<AgeRiskContent>> state = Rx<ViewState<AgeRiskContent>>(
    const ViewLoading<AgeRiskContent>(),
  );
  final Rxn<DateTime> dateOfBirth = Rxn<DateTime>();
  final RxBool understood = false.obs;
  final RxBool submitting = false.obs;

  /// The server said the user is under its minimum age.
  final RxBool serverUnderAge = false.obs;

  /// The error of the last Continue, as a translation key.
  final RxnString submitErrorKey = RxnString();

  AgeRiskContent? get _content => switch (state.value) {
    ViewData(:final data) => data,
    _ => null,
  };

  DateTime get today {
    final now = _now();
    return DateTime(now.year, now.month, now.day);
  }

  DateTime get firstPickerDate => DateTime(today.year - maximumAgeYears);

  DateTime get initialPickerDate =>
      dateOfBirth.value ??
      DateTime(
        today.year - (_content?.minimumAge ?? 0),
        today.month,
        today.day,
      );

  bool get underAge {
    final birth = dateOfBirth.value;
    final content = _content;
    if (birth == null || content == null) return false;
    return serverUnderAge.value ||
        Validators.ageOn(birth, today) < content.minimumAge;
  }

  bool get canContinue =>
      _content != null &&
      dateOfBirth.value != null &&
      !underAge &&
      understood.value &&
      !submitting.value;

  @override
  void onReady() {
    super.onReady();
    unawaited(load());
  }

  Future<void> load({bool refresh = false}) async {
    state.value = const ViewLoading<AgeRiskContent>();
    final config = _config.load(refresh: refresh);
    final eligibility = _eligibility.check();
    state.value = switch ((await config, await eligibility)) {
      (Err(:final failure), _) ||
      (_, Err(:final failure)) => ViewFailure<AgeRiskContent>(failure),
      (Ok(value: final config), Ok(value: final eligibility)) =>
        ViewData<AgeRiskContent>((
          disclosures: config.disclosures,
          minimumAge: eligibility.minimumAge,
        )),
    };
  }

  void setDateOfBirth(DateTime date) {
    dateOfBirth.value = DateTime(date.year, date.month, date.day);
    serverUnderAge.value = false;
    submitErrorKey.value = null;
  }

  Future<void> submit() async {
    final content = _content;
    final birth = dateOfBirth.value;
    if (!canContinue || content == null || birth == null) return;
    submitting.value = true;
    submitErrorKey.value = null;
    try {
      switch (await _account.setDateOfBirth(birth)) {
        case Ok():
          break;
        case Err(failure: ValidationFailure()):
          serverUnderAge.value = true;
          return;
        case Err(:final failure):
          submitErrorKey.value = failure.messageKey;
          return;
      }
      switch (await _account.acceptDisclosures(content.disclosures.version)) {
        case Ok(:final value) when _flow.disclosuresAccepted(value):
          _analytics.track(const DisclosuresAccepted());
          unawaited(_navigation.offAllNamed(Routes.home));
        case Ok():
          // The texts changed after they were shown: show the new ones.
          understood.value = false;
          unawaited(load(refresh: true));
          submitErrorKey.value = 'age_risk.error_version_changed';
        case Err(:final failure):
          submitErrorKey.value = failure.messageKey;
      }
    } finally {
      submitting.value = false;
    }
  }

  void deleteAccount() =>
      unawaited(_navigation.toNamed(Routes.accountDeletion));
}

import 'dart:async';

import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/services/analytics_service.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/core/services/privacy_policy_service.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/validators.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/otp_challenge.dart';
import 'package:foresight/data/repositories/auth_repository.dart';
import 'package:get/get.dart';

/// Sign-in and sign-up in one: a phone number or an email gets a code.
class SignUpViewModel extends GetxController {
  SignUpViewModel({
    required this._auth,
    required this._navigation,
    required this._privacyPolicy,
    required this._analytics,
  });

  static const defaultCountryCode = '+91';

  final AuthRepository _auth;
  final NavigationService _navigation;
  final PrivacyPolicyService _privacyPolicy;
  final AnalyticsService _analytics;

  final Rx<OtpChannel> channel = OtpChannel.phone.obs;

  /// The inline error under the field, as a translation key.
  final RxnString inputErrorKey = RxnString();

  /// Idle, sending, or the failure of the last send.
  final Rx<ViewState<void>> state = Rx<ViewState<void>>(const ViewIdle<void>());

  String countryCode = defaultCountryCode;
  String phoneNumber = '';
  String email = '';

  bool get sending => state.value is ViewLoading<void>;

  void openPrivacyPolicy() => unawaited(_privacyPolicy.open());

  void selectChannel(OtpChannel value) {
    channel.value = value;
    _clearErrors();
  }

  void countryCodeChanged(String value) {
    countryCode = value;
    _clearErrors();
  }

  void phoneNumberChanged(String value) {
    phoneNumber = value;
    _clearErrors();
  }

  void emailChanged(String value) {
    email = value;
    _clearErrors();
  }

  Future<void> sendCode() async {
    if (sending) return;
    final destination = _destination();
    if (destination == null) {
      inputErrorKey.value = _invalidKey;
      return;
    }
    _clearErrors();
    state.value = const ViewLoading<void>();
    switch (await _auth.requestOtp(destination)) {
      case Ok(:final value):
        state.value = const ViewIdle<void>();
        _analytics.track(
          OtpRequested(byPhone: destination.channel == OtpChannel.phone),
        );
        unawaited(_navigation.toNamed(Routes.otp, arguments: value));
      case Err(failure: ValidationFailure()):
        // The server did not accept the number or address.
        state.value = const ViewIdle<void>();
        inputErrorKey.value = _invalidKey;
      case Err(:final failure):
        state.value = ViewFailure<void>(failure);
    }
  }

  String get _invalidKey => channel.value == OtpChannel.phone
      ? 'sign_up.error_invalid_phone'
      : 'sign_up.error_invalid_email';

  OtpDestination? _destination() {
    switch (channel.value) {
      case OtpChannel.phone:
        final phone = Validators.toE164(countryCode, phoneNumber);
        return Validators.isE164Phone(phone)
            ? OtpDestination.phone(phone)
            : null;
      case OtpChannel.email:
        final address = email.trim();
        return Validators.isEmail(address)
            ? OtpDestination.email(address)
            : null;
    }
  }

  void _clearErrors() {
    inputErrorKey.value = null;
    if (state.value is ViewFailure<void>) state.value = const ViewIdle<void>();
  }
}

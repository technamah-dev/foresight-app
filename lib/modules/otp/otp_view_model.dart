import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/services/analytics_service.dart';
import 'package:foresight/core/services/dialog_service.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/otp_challenge.dart';
import 'package:foresight/data/repositories/auth_repository.dart';
import 'package:get/get.dart';

/// Checks the sign-in code. Opened without a challenge (a deep link), it
/// only offers to start again.
class OtpViewModel extends GetxController {
  OtpViewModel({
    required this._challenge,
    required this._auth,
    required this._navigation,
    required this._dialog,
    required this._analytics,
  });

  final AuthRepository _auth;
  final NavigationService _navigation;
  final DialogService _dialog;
  final AnalyticsService _analytics;
  OtpChallenge? _challenge;
  Timer? _countdown;

  final TextEditingController codeController = TextEditingController();
  final Rx<ViewState<void>> state = Rx<ViewState<void>>(const ViewIdle<void>());

  /// The inline error under the code, as a translation key.
  final RxnString errorKey = RxnString();

  /// Seconds until another code may be asked for.
  final RxInt resendSeconds = 0.obs;
  final RxBool resending = false.obs;

  bool get hasChallenge => _challenge != null;

  String get maskedDestination => _challenge?.destination.masked ?? '';

  bool get verifying => state.value is ViewLoading<void>;

  @override
  void onInit() {
    super.onInit();
    final challenge = _challenge;
    if (challenge != null) _startCountdown(challenge.resendAfter);
  }

  @override
  void onClose() {
    _countdown?.cancel();
    codeController.dispose();
    super.onClose();
  }

  Future<void> verify(String code) async {
    final challenge = _challenge;
    if (challenge == null || verifying) return;
    errorKey.value = null;
    state.value = const ViewLoading<void>();
    switch (await _auth.verifyOtp(challenge.destination, code)) {
      case Ok(:final value):
        _analytics.track(SignedIn(newUser: value));
        // Launch loads the server state and picks the next screen.
        unawaited(_navigation.offAllNamed(Routes.launch));
      case Err(:final failure):
        state.value = const ViewIdle<void>();
        errorKey.value = failure is ValidationFailure
            ? 'otp.error_wrong_code'
            : failure.messageKey;
        codeController.clear();
    }
  }

  Future<void> resend() async {
    final challenge = _challenge;
    if (challenge == null || resendSeconds.value > 0 || resending.value) {
      return;
    }
    resending.value = true;
    switch (await _auth.requestOtp(challenge.destination)) {
      case Ok(:final value):
        _challenge = value;
        errorKey.value = null;
        codeController.clear();
        _startCountdown(value.resendAfter);
        _dialog.showMessage('otp.code_sent');
      case Err(:final failure):
        errorKey.value = failure.messageKey;
    }
    resending.value = false;
  }

  void startAgain() => unawaited(_navigation.offAllNamed(Routes.welcome));

  void _startCountdown(Duration wait) {
    _countdown?.cancel();
    resendSeconds.value = wait.inSeconds;
    if (wait.inSeconds <= 0) return;
    _countdown = Timer.periodic(const Duration(seconds: 1), (timer) {
      resendSeconds.value--;
      if (resendSeconds.value <= 0) timer.cancel();
    });
  }
}

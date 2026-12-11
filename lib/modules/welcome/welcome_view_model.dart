import 'dart:async';

import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/core/services/analytics_service.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:get/get.dart';

class WelcomeViewModel extends GetxController {
  WelcomeViewModel({required this._navigation, required this._analytics});

  final NavigationService _navigation;
  final AnalyticsService _analytics;

  /// Sign-in and sign-up are one flow, so both buttons open Sign up.
  void getStarted() {
    _analytics.track(const OnboardingStarted());
    unawaited(_navigation.toNamed(Routes.signUp));
  }

  void signIn() => unawaited(_navigation.toNamed(Routes.signUp));
}

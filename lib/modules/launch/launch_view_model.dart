import 'dart:async';

import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/app_config.dart';
import 'package:foresight/data/repositories/config_repository.dart';
import 'package:foresight/domain/onboarding_flow.dart';
import 'package:get/get.dart';

/// The first route. The session keeps the server's flags in memory only, so
/// after every start, and after every sign-in, this loads them before the
/// first real screen.
class LaunchViewModel extends GetxController {
  LaunchViewModel({
    required this._config,
    required this._session,
    required this._flow,
    required this._navigation,
  });

  final ConfigRepository _config;
  final SessionManager _session;
  final OnboardingFlow _flow;
  final NavigationService _navigation;

  final Rx<ViewState<void>> state = Rx<ViewState<void>>(
    const ViewLoading<void>(),
  );

  static String routeFor(OnboardingStep step) => switch (step) {
    OnboardingStep.regionCheck => Routes.regionCheck,
    OnboardingStep.ageRisk => Routes.ageRisk,
    OnboardingStep.done => Routes.home,
  };

  @override
  void onReady() {
    super.onReady();
    unawaited(start());
  }

  Future<void> start() async {
    state.value = const ViewLoading<void>();
    // Check before Welcome as well as on a restored session. A failed
    // fetch preserves offline behaviour. A known block stays above all routes.
    final config = await _config.load(refresh: true);
    if (isClosed ||
        (config is Ok<AppConfig> && config.value.requiresUpdate())) {
      return;
    }
    // Navigation is not awaited: the future of offAllNamed completes only
    // when the new route is popped.
    if (!_session.isAuthenticated) {
      unawaited(_navigation.offAllNamed(Routes.welcome));
      return;
    }
    switch (await _flow.next()) {
      case Ok(:final value):
        unawaited(_navigation.offAllNamed(routeFor(value)));
      case Err(:final failure):
        state.value = ViewFailure<void>(failure);
    }
  }

  Future<void> signOut() async {
    await _session.signOut();
    unawaited(_navigation.offAllNamed(Routes.welcome));
  }
}

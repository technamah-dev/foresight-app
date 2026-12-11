import 'package:foresight/core/config/env.dart';
import 'package:foresight/core/config/feature_flags.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:get/get.dart';

/// App-wide services. Everything here is permanent and registered under its
/// interface type, so tests can swap in a binding that registers fakes.
class InitialBinding extends Bindings {
  InitialBinding(this.env);

  final Env env;

  @override
  void dependencies() {
    Get
      ..put<Env>(env, permanent: true)
      ..put<FeatureFlagService>(
        FeatureFlagService(flavor: env.flavor),
        permanent: true,
      )
      ..put<SessionService>(const SignedOutSessionService(), permanent: true)
      ..put<NavigationService>(const GetNavigationService(), permanent: true);
    // TODO(sprint-1): API client, secure storage and the real session.
    // TODO(sprint-1): RASP and App Check.
    // TODO(sprint-1): connectivity, analytics and crash reporting.
    // TODO(sprint-3): realtime service.
  }
}

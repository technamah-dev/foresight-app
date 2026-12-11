import 'package:foresight/core/config/env.dart';
import 'package:foresight/core/config/feature_flags.dart';
import 'package:foresight/core/config/flavor.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:get/get.dart';

import 'fake_session_service.dart';

/// Registers the same types as `InitialBinding`, with fakes by default.
/// Pass it to `ForesightApp(initialBinding: ...)`, or call [dependencies]
/// directly in a unit test. Keep a reference to the fakes you pass in.
class TestInitialBinding extends Bindings {
  TestInitialBinding({
    Env? env,
    SessionService? session,
    NavigationService? navigation,
    FeatureFlagService? featureFlags,
  }) : env = env ?? Env.forFlavor(Flavor.dev),
       session = session ?? FakeSessionService(),
       navigation = navigation ?? const GetNavigationService(),
       featureFlags = featureFlags ?? FeatureFlagService(flavor: Flavor.dev);

  final Env env;
  final SessionService session;
  final NavigationService navigation;
  final FeatureFlagService featureFlags;

  @override
  void dependencies() {
    Get
      ..put<Env>(env)
      ..put<FeatureFlagService>(featureFlags)
      ..put<SessionService>(session)
      ..put<NavigationService>(navigation);
  }
}

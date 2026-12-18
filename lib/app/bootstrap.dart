import 'package:flutter/services.dart' show appFlavor;
import 'package:flutter/widgets.dart';
import 'package:foresight/app/app.dart';
import 'package:foresight/app/bindings/initial_binding.dart';
import 'package:foresight/app/startup/app_services.dart';
import 'package:foresight/core/config/env.dart';
import 'package:foresight/core/config/flavor.dart';

/// Builds the app-wide services, then runs the app. Tests pass a [startup]
/// that returns fakes.
Future<void> bootstrap(Flavor flavor, {AppStartup? startup}) async {
  WidgetsFlutterBinding.ensureInitialized();
  assertFlavorMatchesBuild(flavor, buildFlavor: appFlavor);
  // TODO(owner): install the error hooks with the crash reporter (Sentry or
  // Crashlytics), which no sprint has been given yet.
  final env = Env.forFlavor(flavor);
  final services = await (startup ?? DefaultAppStartup()).start(env);
  runApp(
    ForesightApp(
      initialBinding: InitialBinding(env, services),
      theme: services.theme,
    ),
  );
}

/// Throws [StateError] when the native flavour (`--flavor`) and the Dart
/// entrypoint disagree, e.g. `--flavor prod -t lib/main_dev.dart`. A null
/// build flavour (tests, no `--flavor`) is accepted.
void assertFlavorMatchesBuild(Flavor flavor, {required String? buildFlavor}) {
  if (buildFlavor == null || buildFlavor == flavor.name) return;
  throw StateError(
    'Entrypoint lib/main_${flavor.name}.dart was built with '
    '--flavor $buildFlavor. Build with --flavor ${flavor.name} '
    '-t lib/main_${flavor.name}.dart.',
  );
}

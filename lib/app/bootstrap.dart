import 'package:flutter/services.dart' show appFlavor;
import 'package:flutter/widgets.dart';
import 'package:foresight/app/app.dart';
import 'package:foresight/app/bindings/initial_binding.dart';
import 'package:foresight/core/config/env.dart';
import 'package:foresight/core/config/flavor.dart';

Future<void> bootstrap(Flavor flavor) async {
  WidgetsFlutterBinding.ensureInitialized();
  assertFlavorMatchesBuild(flavor, buildFlavor: appFlavor);
  // TODO(sprint-1): install the error hooks together with the crash reporter.
  runApp(ForesightApp(initialBinding: InitialBinding(Env.forFlavor(flavor))));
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

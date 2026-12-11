import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/app.dart';
import 'package:foresight/app/bootstrap.dart';
import 'package:foresight/core/config/env.dart';
import 'package:foresight/core/config/flavor.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:get/get.dart';

import '../helpers/fake_app_startup.dart';
import '../helpers/fake_session_manager.dart';

void main() {
  tearDown(Get.reset);

  group('assertFlavorMatchesBuild', () {
    for (final flavor in Flavor.values) {
      test('accepts ${flavor.name} built with --flavor ${flavor.name}', () {
        expect(
          () => assertFlavorMatchesBuild(flavor, buildFlavor: flavor.name),
          returnsNormally,
        );
      });

      test('accepts ${flavor.name} with no build flavour', () {
        expect(
          () => assertFlavorMatchesBuild(flavor, buildFlavor: null),
          returnsNormally,
        );
      });

      for (final other in Flavor.values.where((f) => f != flavor)) {
        test('rejects ${flavor.name} built with --flavor ${other.name}', () {
          expect(
            () => assertFlavorMatchesBuild(flavor, buildFlavor: other.name),
            throwsA(
              isA<StateError>()
                  .having((e) => e.message, 'message', contains(flavor.name))
                  .having((e) => e.message, 'message', contains(other.name)),
            ),
          );
        });
      }
    }

    test('rejects a build flavour that is not one of ours', () {
      expect(
        () => assertFlavorMatchesBuild(Flavor.prod, buildFlavor: 'Prod'),
        throwsStateError,
      );
      expect(
        () => assertFlavorMatchesBuild(Flavor.dev, buildFlavor: ''),
        throwsStateError,
      );
    });
  });

  group('bootstrap', () {
    for (final flavor in Flavor.values) {
      testWidgets('runs the app with the ${flavor.name} environment and the '
          'services its startup built', (tester) async {
        final session = FakeSessionManager();
        addTearDown(session.close);
        final startup = FakeAppStartup(fakeAppServices(session: session));

        await bootstrap(flavor, startup: startup);
        await tester.pump();

        expect(find.byType(ForesightApp), findsOneWidget);
        expect(startup.envs, hasLength(1));
        expect(startup.envs.single.flavor, flavor);
        expect(Get.find<Env>(), same(startup.envs.single));
        expect(Get.find<SessionService>(), same(session));
        expect(Get.find<SessionService>().isAuthenticated, isFalse);
      });
    }
  });
}

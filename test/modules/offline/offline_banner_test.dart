import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/theme/app_theme.dart';
import 'package:foresight/app/translations/app_translations.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/network/connection_monitor.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/models/app_config.dart';
import 'package:foresight/data/repositories/config_repository.dart';
import 'package:foresight/modules/offline/offline_banner_view.dart';
import 'package:foresight/modules/offline/offline_banner_view_model.dart';
import 'package:get/get.dart';

import '../../helpers/fake_market_repository.dart';
import '../../helpers/screen_harness.dart';

const _banner = "You're offline. Some information may be out of date.";

/// Stands in for `GET /config` through the API client: each load reports to
/// [monitor] the way `DioApiClient` would.
class _ProbeConfig implements ConfigRepository {
  _ProbeConfig(this.monitor);

  final ConnectionMonitor monitor;
  final FakeConfigRepository _config = FakeConfigRepository();
  bool reachable = false;
  int loads = 0;
  final List<bool> refreshes = <bool>[];

  @override
  Future<Result<AppConfig>> load({bool refresh = false}) async {
    loads++;
    refreshes.add(refresh);
    if (!reachable) {
      monitor.reportUnreachable();
      return const Err<AppConfig>(NetworkFailure());
    }
    monitor.reportReachable();
    return await _config.load(refresh: refresh);
  }
}

/// A route with state of its own, to show the banner never resets it.
class _Counter extends StatefulWidget {
  const _Counter();

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  var _count = 0;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: TextButton(
        onPressed: () => setState(() => _count++),
        child: Text(
          'Taps $_count, top inset ${MediaQuery.paddingOf(context).top}',
        ),
      ),
    ),
  );
}

void main() {
  late ConnectionMonitor monitor;
  late _ProbeConfig config;

  setUp(() {
    monitor = ConnectionMonitor();
    config = _ProbeConfig(monitor);
  });

  tearDown(() async {
    Get.reset();
    await monitor.close();
  });

  OfflineBannerViewModel register() {
    final viewModel = Get.put<OfflineBannerViewModel>(
      OfflineBannerViewModel(connection: monitor, config: config),
    );
    return viewModel;
  }

  /// Stops the check timer before the test checks for pending timers.
  void close() => Get.find<OfflineBannerViewModel>().onClose();

  Future<void> pumpApp(WidgetTester tester, {double textScale = 1}) async {
    tester.view
      ..devicePixelRatio = 1
      ..padding = const FakeViewPadding(top: 48);
    addTearDown(tester.view.reset);
    await tester.binding.setSurfaceSize(phoneSize);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      GetMaterialApp(
        theme: AppTheme.light,
        translations: AppTranslations(),
        locale: AppTranslations.locale,
        fallbackLocale: AppTranslations.fallbackLocale,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: OfflineBannerView(child: child!),
        ),
        home: const _Counter(),
      ),
    );
    await tester.pump();
  }

  group('view model', () {
    testWidgets('follows the monitor, including a status before it', (
      tester,
    ) async {
      monitor.reportUnreachable();
      final viewModel = register();
      expect(viewModel.offline.value, isTrue);

      monitor.reportReachable();
      expect(viewModel.offline.value, isFalse);
    });

    testWidgets('checks /config every 15 seconds only while offline', (
      tester,
    ) async {
      register();
      await tester.pump(OfflineBannerViewModel.checkInterval * 2);
      expect(config.loads, 0);

      monitor.reportUnreachable();
      await tester.pump(OfflineBannerViewModel.checkInterval);
      expect(config.loads, 1);
      expect(config.refreshes, <bool>[true]);

      config.reachable = true;
      await tester.pump(OfflineBannerViewModel.checkInterval);
      expect(config.loads, 2);

      await tester.pump(OfflineBannerViewModel.checkInterval * 3);
      expect(config.loads, 2);
    });

    testWidgets('one check at a time, and none while online', (tester) async {
      final viewModel = register();
      await viewModel.check();
      expect(config.loads, 0);

      monitor.reportUnreachable();
      final first = viewModel.check();
      expect(viewModel.checking.value, isTrue);
      await viewModel.check();
      await first;
      expect(config.loads, 1);
      expect(viewModel.checking.value, isFalse);
      close();
    });

    testWidgets('closed: stops checking and following', (tester) async {
      final viewModel = register();
      monitor.reportUnreachable();
      viewModel.onClose();
      await tester.pump(OfflineBannerViewModel.checkInterval * 2);
      monitor.reportReachable();

      expect(config.loads, 0);
      expect(viewModel.offline.value, isTrue);
      await viewModel.check();
      expect(config.loads, 0);
    });
  });

  group('view', () {
    for (final scale in <double>[1, 2]) {
      testWidgets('shows above the route at ${scale}x text', (tester) async {
        final handle = tester.ensureSemantics();
        register();
        await pumpApp(tester, textScale: scale);
        expect(find.text(_banner), findsNothing);
        expect(find.text('Taps 0, top inset 48.0'), findsOneWidget);

        monitor.reportUnreachable();
        await tester.pump();
        expect(find.text(_banner), findsOneWidget);
        expect(find.text('Taps 0, top inset 0.0'), findsOneWidget);
        expect(
          tester.getTopLeft(find.byIcon(Icons.wifi_off_rounded)).dy,
          greaterThanOrEqualTo(48),
        );
        expect(tester.takeException(), isNull);
        await expectAccessibleScreen(tester);
        handle.dispose();
        close();
      });
    }

    testWidgets('the route keeps its state as the banner comes and goes', (
      tester,
    ) async {
      register();
      await pumpApp(tester);
      await tester.tap(find.textContaining('Taps 0'));
      await tester.pump();

      monitor.reportUnreachable();
      await tester.pump();
      expect(find.text('Taps 1, top inset 0.0'), findsOneWidget);

      monitor.reportReachable();
      await tester.pump();
      expect(find.text('Taps 1, top inset 48.0'), findsOneWidget);
    });

    testWidgets('Try again checks, and the banner goes once online', (
      tester,
    ) async {
      register();
      await pumpApp(tester);
      monitor.reportUnreachable();
      await tester.pump();

      await tester.tap(find.text('Try again'));
      await tester.pump();
      expect(config.loads, 1);
      expect(find.text(_banner), findsOneWidget);

      config.reachable = true;
      await tester.tap(find.text('Try again'));
      await tester.pump();
      expect(config.loads, 2);
      expect(find.text(_banner), findsNothing);
    });

    testWidgets('screen readers hear it as it appears', (tester) async {
      final handle = tester.ensureSemantics();
      register();
      await pumpApp(tester);
      monitor.reportUnreachable();
      await tester.pump();

      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Semantics && (widget.properties.liveRegion ?? false),
        ),
        findsOneWidget,
      );
      handle.dispose();
      close();
    });
  });
}

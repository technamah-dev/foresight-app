// Goldens for the Sprint 4 trading widgets. Like the other goldens, text
// renders in the test font until Inter is in the repository; regenerate
// with `flutter test --update-goldens test/app/widgets`.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/theme/app_theme.dart';
import 'package:foresight/app/translations/app_translations.dart';
import 'package:foresight/app/widgets/points_text.dart';
import 'package:foresight/app/widgets/side_toggle.dart';
import 'package:foresight/app/widgets/trade_summary.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/points.dart';
import 'package:foresight/data/models/practice.dart';
import 'package:foresight/data/models/price.dart';
import 'package:get/get.dart';

void main() {
  tearDown(Get.reset);

  Future<void> golden(
    WidgetTester tester,
    String name,
    Widget child, {
    Size size = const Size(360, 120),
  }) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      GetMaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        translations: AppTranslations(),
        locale: AppTranslations.locale,
        home: Scaffold(
          body: RepaintBoundary(
            key: const ValueKey<String>('golden'),
            child: Padding(padding: const EdgeInsets.all(16), child: child),
          ),
        ),
      ),
    );
    await expectLater(
      find.byKey(const ValueKey<String>('golden')),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('TradeSummary estimate and fill', (tester) async {
    await golden(
      tester,
      'trade_summary',
      Column(
        children: <Widget>[
          TradeSummary.estimate(
            OrderEstimate.of(Points.whole(25), Price(4300)),
          ),
          const SizedBox(height: 12),
          TradeSummary(
            contracts: 1250,
            maxPayout: Points.whole(1250),
            maxLoss: Points.whole(525),
            fee: Points.zero,
          ),
        ],
      ),
      size: const Size(360, 460),
    );
  });

  testWidgets('SideToggle and PointsText', (tester) async {
    await golden(
      tester,
      'side_toggle_points',
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SideToggle(side: MarketSide.yes, onChanged: (_) {}),
          const SizedBox(height: 8),
          SideToggle(side: MarketSide.no, onChanged: (_) {}),
          const SizedBox(height: 12),
          PointsText(Points(997960)),
          PointsText.change(Points.whole(20)),
          PointsText.change(Points(-2100)),
        ],
      ),
      size: const Size(360, 220),
    );
  });
}

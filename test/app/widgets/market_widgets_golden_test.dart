// Goldens for the Sprint 3 market widgets. Like the core goldens, text
// renders in the test font until Inter is in the repository; regenerate
// with `flutter test --update-goldens test/app/widgets`.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/theme/app_theme.dart';
import 'package:foresight/app/translations/app_translations.dart';
import 'package:foresight/app/widgets/market_card.dart';
import 'package:foresight/app/widgets/price_pill.dart';
import 'package:foresight/app/widgets/probability_chart.dart';
import 'package:foresight/data/models/candle.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/price.dart';
import 'package:get/get.dart';

import 'market_test_data.dart';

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

  // Noon UTC is the same calendar day from UTC-11 to UTC+11, so the close
  // date in the image does not depend on the machine's time zone.
  final close = DateTime.utc(2027, 1, 13, 12);

  testWidgets('PricePill sides', (tester) async {
    await golden(
      tester,
      'price_pill',
      Wrap(
        spacing: 8,
        children: <Widget>[
          PricePill(side: MarketSide.yes, price: Price(4100)),
          PricePill(side: MarketSide.no, price: Price(5900)),
          const PricePill(side: MarketSide.yes, price: null),
        ],
      ),
      size: const Size(360, 80),
    );
  });

  testWidgets('MarketCard variants', (tester) async {
    await golden(
      tester,
      'market_card',
      Column(
        children: <Widget>[
          MarketCard(
            market: sampleMarket(
              volume24h: Quantity.whole(18342),
              closeTime: close,
            ),
            onTap: () {},
            featured: true,
          ),
          const SizedBox(height: 10),
          MarketCard(
            market: sampleMarket(
              title: 'Will it snow in the sample city on Jan 13?',
              category: 'weather',
              lastPrice: Price(1800),
              previousPrice: Price(2400),
              yesAsk: Price(1900),
              noAsk: Price(8200),
              volume: Quantity.whole(1250000),
            ),
            onTap: () {},
          ),
          const SizedBox(height: 10),
          MarketCard(
            market: sampleMarket(
              title: 'Will the sample film win best picture?',
              category: 'culture',
              status: MarketStatus.closed,
              yesAsk: null,
              previousPrice: null,
            ),
            onTap: () {},
          ),
        ],
      ),
      size: const Size(360, 720),
    );
  });

  testWidgets('ProbabilityChart with data and empty', (tester) async {
    await golden(
      tester,
      'probability_chart',
      Column(
        children: <Widget>[
          ProbabilityChart(
            points: samplePoints(<int>[
              38, 39, 41, 40, 42, 41, 44, 43, 45, 44, 42, 43, //
            ]),
            range: CandleRange.week,
          ),
          const SizedBox(height: 16),
          const ProbabilityChart(
            points: <ChartPoint>[],
            range: CandleRange.day,
            height: 80,
          ),
        ],
      ),
      size: const Size(360, 340),
    );
  });
}

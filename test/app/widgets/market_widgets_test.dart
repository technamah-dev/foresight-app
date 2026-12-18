import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/formatters.dart';
import 'package:foresight/app/theme/app_typography.dart';
import 'package:foresight/app/theme/semantic_colors.dart';
import 'package:foresight/app/widgets/app_navigation_bar.dart';
import 'package:foresight/app/widgets/attribution_note.dart';
import 'package:foresight/app/widgets/category_chips.dart';
import 'package:foresight/app/widgets/market_card.dart';
import 'package:foresight/app/widgets/price_pill.dart';
import 'package:foresight/app/widgets/probability_chart.dart';
import 'package:foresight/app/widgets/stale_data_banner.dart';
import 'package:foresight/app/widgets/state_views.dart';
import 'package:foresight/data/models/candle.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/price.dart';
import 'package:get/get.dart';

import '../../helpers/screen_harness.dart';
import 'market_test_data.dart';

void main() {
  tearDown(Get.reset);

  Widget frame(Widget child) => Scaffold(
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[child],
    ),
  );

  Text textOf(WidgetTester tester, String text) =>
      tester.widget<Text>(find.text(text));

  group('PricePill', () {
    testWidgets('shows each side with its label and colours', (tester) async {
      await pumpScreen(
        tester,
        frame(
          Row(
            children: <Widget>[
              PricePill(side: MarketSide.yes, price: Price(4100)),
              PricePill(side: MarketSide.no, price: Price(5900)),
            ],
          ),
        ),
      );
      final context = tester.element(find.byType(Row).first);
      final colors = SemanticColors.of(context);

      expect(textOf(tester, 'Yes 41').style?.color, colors.yes);
      expect(textOf(tester, 'No 59').style?.color, colors.no);
      expect(textOf(tester, 'Yes 41').style?.fontSize, 12);
      final boxes = tester
          .widgetList<DecoratedBox>(
            find.descendant(
              of: find.byType(PricePill),
              matching: find.byType(DecoratedBox),
            ),
          )
          .map((box) => (box.decoration as BoxDecoration).color)
          .toList();
      expect(boxes, <Color>[colors.yesContainer, colors.noContainer]);
      // Display only: the labels merge into whatever holds the pills.
      expect(find.bySemanticsLabel(RegExp(r'^Yes 41\nNo 59$')), findsOneWidget);
    });

    testWidgets('with no price, shows a dash and says so', (tester) async {
      await pumpScreen(
        tester,
        frame(const PricePill(side: MarketSide.no, price: null)),
      );

      expect(find.text('No –'), findsOneWidget);
      expect(find.bySemanticsLabel('No, no price yet'), findsOneWidget);
    });
  });

  group('MarketCard', () {
    final close = DateTime.utc(2027, 1, 13, 12);

    testWidgets('shows the market and calls back when tapped', (tester) async {
      var taps = 0;
      await pumpScreen(
        tester,
        frame(
          MarketCard(
            market: sampleMarket(
              volume24h: Quantity.parse('18342.00', 'volume24h'),
              volume: Quantity.whole(90000),
              closeTime: close,
            ),
            onTap: () => taps++,
          ),
        ),
      );

      expect(find.text('Economy'), findsOneWidget);
      expect(
        find.text('Will the sample index close above 100 on Jan 13?'),
        findsOneWidget,
      );
      expect(find.text('42% chance'), findsOneWidget);
      expect(find.text('▲ 3'), findsOneWidget);
      expect(find.text('Yes 41'), findsOneWidget);
      expect(find.text('No 59'), findsOneWidget);
      expect(
        find.text('18.3K traded · Closes ${Formatters.date(close)}'),
        findsOneWidget,
      );

      await tester.tap(find.byType(MarketCard));
      expect(taps, 1);
    });

    testWidgets('reads as one button with every figure', (tester) async {
      await pumpScreen(
        tester,
        frame(MarketCard(market: sampleMarket(), onTap: () {})),
      );

      final node = tester.getSemantics(find.byType(InkWell));
      expect(node, isSemantics(isButton: true, hasTapAction: true));
      for (final part in <String>[
        'Economy',
        'Will the sample index close above 100 on Jan 13?',
        '42% chance',
        'Up 3 percentage points',
        'Yes 41',
        'No 59',
      ]) {
        expect(node.label, contains(part));
      }
      expect(node.label, isNot(contains('▲')));
    });

    testWidgets('falls back to total volume, and leaves out what it lacks', (
      tester,
    ) async {
      await pumpScreen(
        tester,
        frame(
          MarketCard(
            market: sampleMarket(volume: Quantity.whole(1250000)),
            onTap: () {},
          ),
        ),
      );
      expect(find.text('1.25M traded'), findsOneWidget);
      expect(find.textContaining('Closes'), findsNothing);
    });

    testWidgets('with no chance, change, volume or close, shows the prices', (
      tester,
    ) async {
      await pumpScreen(
        tester,
        frame(
          MarketCard(
            market: sampleMarket(
              lastPrice: null,
              yesAsk: null,
              previousPrice: null,
            ),
            onTap: () {},
          ),
        ),
      );

      expect(find.textContaining('chance'), findsNothing);
      expect(find.byType(ChangeLabel), findsNothing);
      expect(find.textContaining('traded'), findsNothing);
      expect(find.text('Yes –'), findsOneWidget);
      expect(find.text('No 59'), findsOneWidget);
    });

    testWidgets('labels every status but open', (tester) async {
      for (final status in MarketStatus.values) {
        await pumpScreen(
          tester,
          frame(
            MarketCard(
              key: ValueKey<MarketStatus>(status),
              market: sampleMarket(status: status),
              onTap: () {},
            ),
          ),
        );
        final key = MarketCard.statusKey(status);
        if (status == MarketStatus.open) {
          expect(key, isNull);
        } else {
          expect(find.text(key!.tr), findsOneWidget, reason: status.name);
        }
      }
      expect(MarketCard.statusKey(MarketStatus.closed), 'market.status.closed');
      expect(
        MarketCard.statusKey(MarketStatus.upcoming),
        'market.status.upcoming',
      );
      expect(
        MarketCard.statusKey(MarketStatus.settled),
        'market.status.settled',
      );
      expect(
        MarketCard.statusKey(MarketStatus.unknown),
        'market.status.unknown',
      );
    });

    testWidgets('names the four categories, and shows others as sent', (
      tester,
    ) async {
      await pumpScreen(tester, frame(const SizedBox()));
      const names = <String, String>{
        'economy': 'Economy',
        'crypto': 'Crypto',
        'culture': 'Culture',
        'weather': 'Weather',
        'Politics': 'Politics',
      };
      for (final MapEntry(:key, :value) in names.entries) {
        expect(
          MarketCard.categoryLabel(sampleMarket(category: key)),
          value,
          reason: key,
        );
      }
    });

    testWidgets('the featured card uses the larger styles', (tester) async {
      await pumpScreen(
        tester,
        frame(
          Column(
            children: <Widget>[
              MarketCard(
                market: sampleMarket(title: 'Featured'),
                onTap: () {},
                featured: true,
              ),
              MarketCard(
                market: sampleMarket(title: 'Plain'),
                onTap: () {},
              ),
            ],
          ),
        ),
      );
      final theme = Theme.of(tester.element(find.byType(Column).first));

      expect(
        textOf(tester, 'Featured').style?.fontSize,
        theme.textTheme.titleLarge?.fontSize,
      );
      expect(
        textOf(tester, 'Plain').style?.fontSize,
        theme.textTheme.titleSmall?.fontSize,
      );
      final chances = tester
          .widgetList<Text>(find.text('42% chance'))
          .map((text) => text.style?.fontSize)
          .toList();
      expect(chances, <double?>[
        theme.textTheme.headlineSmall?.fontSize,
        theme.textTheme.titleMedium?.fontSize,
      ]);
    });

    testWidgets('fits at 200% text', (tester) async {
      await pumpScreen(
        tester,
        frame(
          MarketCard(
            market: sampleMarket(
              title:
                  'Will the sample index close above 100 on the last trading '
                  'day of the month, as published by the sample source?',
              status: MarketStatus.closed,
              volume24h: Quantity.whole(18342),
              closeTime: close,
            ),
            onTap: () {},
            featured: true,
          ),
        ),
        textScale: 2,
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Yes 41'), findsOneWidget);
    });
  });

  group('ChangeLabel', () {
    testWidgets('a fall reads as down, in words', (tester) async {
      await pumpScreen(tester, frame(const ChangeLabel(change: -320)));

      expect(find.text('▼ 3'), findsOneWidget);
      expect(find.bySemanticsLabel('Down 3 percentage points'), findsOneWidget);
    });

    testWidgets('a change under half a point shows nothing', (tester) async {
      await pumpScreen(tester, frame(const ChangeLabel(change: 49)));

      expect(find.byType(Text), findsNothing);
    });

    testWidgets('is never told by colour alone', (tester) async {
      await pumpScreen(tester, frame(const ChangeLabel(change: 300)));
      final context = tester.element(find.byType(ChangeLabel));

      expect(
        textOf(tester, '▲ 3').style?.color,
        Theme.of(context).colorScheme.onSurfaceVariant,
      );
      expect(textOf(tester, '▲ 3').style?.fontWeight, AppTypography.bold);
    });
  });

  group('CategoryChips', () {
    testWidgets('shows All and the four categories, one selected', (
      tester,
    ) async {
      await pumpScreen(
        tester,
        frame(
          CategoryChips(selected: MarketCategory.crypto, onSelected: (_) {}),
        ),
      );

      final chips = tester
          .widgetList<ChoiceChip>(find.byType(ChoiceChip))
          .toList();
      expect(chips, hasLength(5));
      expect(chips.map((chip) => (chip.label as Text).data), <String>[
        'All',
        'Economy',
        'Crypto',
        'Culture',
        'Weather',
      ]);
      expect(chips.map((chip) => chip.selected), <bool>[
        false,
        false,
        true,
        false,
        false,
      ]);
      expect(chips.every((chip) => chip.showCheckmark == false), isTrue);
    });

    testWidgets('reports a new choice only', (tester) async {
      final picks = <MarketCategory?>[];
      await pumpScreen(
        tester,
        frame(
          CategoryChips(
            selected: MarketCategory.economy,
            onSelected: picks.add,
          ),
        ),
      );

      await tester.tap(find.text('Economy'));
      await tester.ensureVisible(find.text('Weather'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Weather'));
      await tester.ensureVisible(find.text('All'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('All'));
      expect(picks, <MarketCategory?>[MarketCategory.weather, null]);
    });

    testWidgets('as links, none is chosen and every tap reports', (
      tester,
    ) async {
      final picks = <MarketCategory?>[];
      await pumpScreen(
        tester,
        frame(CategoryChips.links(onSelected: picks.add)),
      );

      final chips = tester.widgetList<ChoiceChip>(find.byType(ChoiceChip));
      expect(chips.any((chip) => chip.selected), isFalse);
      await tester.tap(find.text('All'));
      await tester.tap(find.text('All'));
      await tester.tap(find.text('Crypto'));
      expect(picks, <MarketCategory?>[null, null, MarketCategory.crypto]);
    });

    test('has a label for every choice', () {
      expect(CategoryChips.labelKey(null), 'category.all');
      for (final category in MarketCategory.values) {
        expect(CategoryChips.labelKey(category), 'category.${category.name}');
      }
    });

    testWidgets('chips are at least 44 high', (tester) async {
      await pumpScreen(
        tester,
        frame(CategoryChips(selected: null, onSelected: (_) {})),
      );
      for (final element in find.byType(ChoiceChip).evaluate()) {
        expect(
          tester.getSize(find.byWidget(element.widget)).height,
          greaterThanOrEqualTo(44),
        );
      }
    });
  });

  group('AppNavigationBar', () {
    testWidgets('shows the four tabs and reports a change of tab', (
      tester,
    ) async {
      final picks = <AppTab>[];
      await pumpScreen(
        tester,
        Scaffold(
          bottomNavigationBar: AppNavigationBar(
            current: AppTab.markets,
            onSelected: picks.add,
          ),
        ),
      );

      for (final label in <String>['Home', 'Markets', 'Portfolio', 'Profile']) {
        expect(find.text(label), findsOneWidget);
      }
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        AppTab.markets.index,
      );

      await tester.tap(find.text('Markets'));
      await tester.tap(find.text('Profile'));
      await tester.tap(find.text('Home'));
      await tester.tap(find.text('Portfolio'));
      expect(picks, <AppTab>[AppTab.profile, AppTab.home, AppTab.portfolio]);
    });

    testWidgets('caps its text at 130% so four labels fit', (tester) async {
      await pumpScreen(
        tester,
        Scaffold(
          bottomNavigationBar: AppNavigationBar(
            current: AppTab.home,
            onSelected: (_) {},
          ),
        ),
        textScale: 2,
      );

      final scaler = MediaQuery.textScalerOf(tester.element(find.text('Home')));
      expect(scaler.scale(10), closeTo(13, 0.001));
      expect(tester.takeException(), isNull);
    });
  });

  group('StaleDataBanner', () {
    testWidgets('says the data may be old, and is announced', (tester) async {
      await pumpScreen(tester, frame(const StaleDataBanner()));

      expect(find.text('Prices may be out of date.'), findsOneWidget);
      expect(find.byType(TextButton), findsNothing);
      final semantics = tester.widget<Semantics>(
        find
            .descendant(
              of: find.byType(StaleDataBanner),
              matching: find.byType(Semantics),
            )
            .first,
      );
      expect(semantics.properties.liveRegion, isTrue);
    });

    testWidgets('offers Retry when given one', (tester) async {
      var retries = 0;
      await pumpScreen(
        tester,
        frame(StaleDataBanner(onRetry: () => retries++)),
        textScale: 2,
      );

      await tester.tap(find.text('Try again'));
      expect(retries, 1);
      expect(tester.takeException(), isNull);
    });
  });

  group('AttributionNote', () {
    testWidgets('shows the text from the config', (tester) async {
      await pumpScreen(
        tester,
        frame(const AttributionNote(text: 'Sample attribution.')),
      );
      expect(find.text('Sample attribution.'), findsOneWidget);
    });

    testWidgets('with no text, shows the credit the licence requires', (
      tester,
    ) async {
      for (final text in <String?>[null, '', '   ']) {
        await pumpScreen(tester, frame(AttributionNote(text: text)));
        expect(
          find.text('Powered by Kalshi Research'),
          findsOneWidget,
          reason: '"$text"',
        );
      }
    });
  });

  group('ProbabilityChart.bounds', () {
    test('rounds outward to whole points', () {
      final points = <ChartPoint>[
        (time: DateTime.utc(2027), chance: Price(3850)),
        (time: DateTime.utc(2027, 1, 2), chance: Price(6120)),
      ];
      expect(ProbabilityChart.bounds(points), (low: 3800, high: 6200));
    });

    test('spans at least ten points around a flat market', () {
      expect(ProbabilityChart.bounds(samplePoints(<int>[50, 50, 50])), (
        low: 4500,
        high: 5500,
      ));
      expect(ProbabilityChart.bounds(samplePoints(<int>[40, 44])), (
        low: 3700,
        high: 4700,
      ));
    });

    test('holds every point, whatever the data', () {
      final random = math.Random(3);
      for (var run = 0; run < 500; run++) {
        final points =
            samplePoints(<int>[
                  for (var i = 0; i < 1 + random.nextInt(6); i++) 0,
                ])
                .map(
                  (point) =>
                      (time: point.time, chance: Price(random.nextInt(10001))),
                )
                .toList();
        final (:low, :high) = ProbabilityChart.bounds(points);
        expect(low % 100, 0);
        expect(high % 100, 0);
        expect(high - low, greaterThanOrEqualTo(ProbabilityChart.minSpan));
        expect(low, greaterThanOrEqualTo(0));
        expect(high, lessThanOrEqualTo(10000));
        for (final point in points) {
          expect(point.chance.tenThousandths, inInclusiveRange(low, high));
        }
      }
    });

    test('stays inside 0 to 100%', () {
      expect(ProbabilityChart.bounds(samplePoints(<int>[2, 3])), (
        low: 0,
        high: 1000,
      ));
      expect(ProbabilityChart.bounds(samplePoints(<int>[98, 99])), (
        low: 9000,
        high: 10000,
      ));
      expect(ProbabilityChart.bounds(samplePoints(<int>[0, 100])), (
        low: 0,
        high: 10000,
      ));
    });
  });

  group('ProbabilityChart', () {
    testWidgets('draws the line with its bounds and a summary', (tester) async {
      await pumpScreen(
        tester,
        frame(
          ProbabilityChart(
            points: samplePoints(<int>[38, 40, 39, 43]),
            range: CandleRange.week,
          ),
        ),
      );

      expect(find.text('46%'), findsOneWidget);
      expect(find.text('36%'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Chance over the last week: 38% to 43%'),
        findsOneWidget,
      );
      final boundary = find.descendant(
        of: find.byType(ProbabilityChart),
        matching: find.byType(RepaintBoundary),
      );
      expect(
        tester.widget<RepaintBoundary>(boundary).child,
        isA<CustomPaint>(),
      );
      final paint = tester.widget<CustomPaint>(
        find.descendant(
          of: find.byType(ProbabilityChart),
          matching: find.byType(CustomPaint),
        ),
      );
      final painter = paint.painter! as ProbabilityChartPainter;
      expect((painter.low, painter.high), (3600, 4600));
      expect(
        tester.getSize(find.byType(ProbabilityChart)).height,
        ProbabilityChart.defaultHeight,
      );
    });

    testWidgets('with fewer than two points, says so at the same height', (
      tester,
    ) async {
      for (final points in <List<ChartPoint>>[
        const <ChartPoint>[],
        samplePoints(<int>[40]),
      ]) {
        await pumpScreen(
          tester,
          frame(ProbabilityChart(points: points, range: CandleRange.day)),
        );
        expect(
          find.text('Not enough trades to draw a chart yet.'),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byType(ProbabilityChart),
            matching: find.byType(CustomPaint),
          ),
          findsNothing,
        );
        expect(
          tester.getSize(find.byType(ProbabilityChart)).height,
          ProbabilityChart.defaultHeight,
        );
      }
    });

    testWidgets('names every range in its summary', (tester) async {
      await pumpScreen(tester, frame(const SizedBox()));
      final points = samplePoints(<int>[10, 90]);
      const expected = <CandleRange, String>{
        CandleRange.day: 'Chance over the last day: 10% to 90%',
        CandleRange.week: 'Chance over the last week: 10% to 90%',
        CandleRange.month: 'Chance over the last month: 10% to 90%',
        CandleRange.all: 'Chance over all time: 10% to 90%',
      };
      for (final MapEntry(:key, :value) in expected.entries) {
        expect(ProbabilityChart.summary(points, key), value);
      }
    });

    testWidgets('fits at 200% text', (tester) async {
      await pumpScreen(
        tester,
        frame(
          ProbabilityChart(
            points: samplePoints(<int>[38, 43]),
            range: CandleRange.month,
          ),
        ),
        textScale: 2,
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('ProbabilityChartPainter', () {
    ProbabilityChartPainter painter(
      List<ChartPoint> points, {
      int low = 0,
      int high = 10000,
      Color line = Colors.blue,
    }) => ProbabilityChartPainter(
      points: points,
      low: low,
      high: high,
      line: line,
      grid: Colors.grey,
    );

    const inset = ProbabilityChartPainter.inset;

    test('places points by time between the bounds', () {
      final points = <ChartPoint>[
        (time: DateTime.utc(2027), chance: Price(4000)),
        (time: DateTime.utc(2027, 1, 1, 1), chance: Price(5000)),
        (time: DateTime.utc(2027, 1, 1, 4), chance: Price(6000)),
      ];
      final offsets = painter(
        points,
        low: 4000,
        high: 6000,
      ).offsets(const Size(100 + inset * 2, 50 + inset * 2));

      expect(offsets[0], const Offset(inset, 50 + inset));
      expect(offsets[1], const Offset(25 + inset, 25 + inset));
      expect(offsets[2], const Offset(100 + inset, inset));
    });

    test('spreads points evenly when they share one instant', () {
      final time = DateTime.utc(2027);
      final offsets = painter(<ChartPoint>[
        (time: time, chance: Price(5000)),
        (time: time, chance: Price(5000)),
        (time: time, chance: Price(5000)),
      ]).offsets(const Size(100 + inset * 2, 10));

      expect(offsets.map((offset) => offset.dx), <double>[
        inset,
        50 + inset,
        100 + inset,
      ]);
    });

    test('repaints only when something drawn changes', () {
      final points = samplePoints(<int>[40, 50]);
      final base = painter(points);

      expect(base.shouldRepaint(painter(points)), isFalse);
      expect(base.shouldRepaint(painter(samplePoints(<int>[40, 50]))), isTrue);
      expect(base.shouldRepaint(painter(points, low: 100)), isTrue);
      expect(base.shouldRepaint(painter(points, high: 9000)), isTrue);
      expect(base.shouldRepaint(painter(points, line: Colors.red)), isTrue);
      expect(
        base.shouldRepaint(
          ProbabilityChartPainter(
            points: points,
            low: 0,
            high: 10000,
            line: Colors.blue,
            grid: Colors.black,
          ),
        ),
        isTrue,
      );
    });
  });

  group('ChartRangeTabs', () {
    testWidgets('shows the four ranges and reports a change', (tester) async {
      final picks = <CandleRange>[];
      await pumpScreen(
        tester,
        frame(
          ChartRangeTabs(selected: CandleRange.week, onSelected: picks.add),
        ),
      );

      for (final label in <String>['1D', '1W', '1M', 'All']) {
        expect(find.text(label), findsOneWidget);
      }
      for (final tip in <String>[
        'Last day',
        'Last week',
        'Last month',
        'All time',
      ]) {
        expect(find.byTooltip(tip), findsOneWidget);
      }
      final button = tester.widget<SegmentedButton<CandleRange>>(
        find.byType(SegmentedButton<CandleRange>),
      );
      expect(button.selected, <CandleRange>{CandleRange.week});
      expect(button.showSelectedIcon, isFalse);

      await tester.tap(find.text('1W'));
      await tester.tap(find.text('1M'));
      await tester.tap(find.text('All'));
      await tester.tap(find.text('1D'));
      expect(picks, <CandleRange>[
        CandleRange.month,
        CandleRange.all,
        CandleRange.day,
      ]);
    });

    testWidgets('each tab is at least 44 high', (tester) async {
      await pumpScreen(
        tester,
        frame(ChartRangeTabs(selected: CandleRange.day, onSelected: (_) {})),
      );
      expect(
        tester.getSize(find.byType(SegmentedButton<CandleRange>)).height,
        greaterThanOrEqualTo(44),
      );
    });
  });

  group('EmptyView', () {
    testWidgets('shows the title, message and action', (tester) async {
      var taps = 0;
      await pumpScreen(
        tester,
        Scaffold(
          body: EmptyView(
            titleKey: 'category.all',
            messageKey: 'chart.empty',
            icon: Icons.search_off,
            actionLabelKey: 'common.retry',
            onAction: () => taps++,
          ),
        ),
      );

      expect(find.text('All'), findsOneWidget);
      expect(
        find.text('Not enough trades to draw a chart yet.'),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.search_off), findsOneWidget);
      final title = tester.widget<Semantics>(
        find
            .ancestor(of: find.text('All'), matching: find.byType(Semantics))
            .first,
      );
      expect(title.properties.header, isTrue);

      await tester.tap(find.text('Try again'));
      expect(taps, 1);
    });

    testWidgets('has no action unless given both label and callback', (
      tester,
    ) async {
      for (final view in <EmptyView>[
        const EmptyView(messageKey: 'chart.empty'),
        const EmptyView(
          messageKey: 'chart.empty',
          actionLabelKey: 'common.retry',
        ),
        EmptyView(messageKey: 'chart.empty', onAction: () {}),
      ]) {
        await pumpScreen(tester, Scaffold(body: view));
        expect(find.byType(OutlinedButton), findsNothing);
        expect(find.byIcon(Icons.inbox_outlined), findsOneWidget);
      }
    });

    testWidgets('fits at 200% text', (tester) async {
      await pumpScreen(
        tester,
        Scaffold(
          body: EmptyView(
            titleKey: 'category.all',
            messageKey: 'chart.empty',
            actionLabelKey: 'common.retry',
            onAction: () {},
          ),
        ),
        textScale: 2,
      );
      expect(tester.takeException(), isNull);
    });
  });
}

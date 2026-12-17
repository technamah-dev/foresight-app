import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/theme/semantic_colors.dart';
import 'package:foresight/app/widgets/detail_card.dart';
import 'package:foresight/app/widgets/failure_note.dart';
import 'package:foresight/app/widgets/points_text.dart';
import 'package:foresight/app/widgets/side_toggle.dart';
import 'package:foresight/app/widgets/trade_summary.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/points.dart';
import 'package:foresight/data/models/practice.dart';
import 'package:foresight/data/models/price.dart';
import 'package:get/get.dart';

import '../../helpers/screen_harness.dart';

void main() {
  tearDown(Get.reset);

  Widget frame(Widget child) => Scaffold(
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[child],
    ),
  );

  /// Its own semantics node, so labels of siblings are not merged.
  Widget node(Widget child) => Semantics(container: true, child: child);

  Future<void> meetsGuidelines(WidgetTester tester) async {
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
  }

  group('PointsText', () {
    testWidgets('an amount with its unit, singular for one', (tester) async {
      await pumpScreen(
        tester,
        frame(
          Column(
            children: <Widget>[
              node(PointsText(Points.whole(10000))),
              node(PointsText(Points.whole(1))),
              node(PointsText(Points(150))),
              node(const PointsText(Points.zero)),
            ],
          ),
        ),
      );

      for (final text in <String>[
        '10,000 points',
        '1 point',
        '1.50 points',
        '0 points',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
        expect(find.bySemanticsLabel(text), findsOneWidget, reason: text);
      }
    });

    testWidgets('a change shows an arrow and reads out in words', (
      tester,
    ) async {
      await pumpScreen(
        tester,
        frame(
          Column(
            children: <Widget>[
              node(PointsText.change(Points.whole(1))),
              node(PointsText.change(Points.whole(-21))),
              node(const PointsText.change(Points.zero)),
            ],
          ),
        ),
      );

      expect(find.text('▲ 1 point'), findsOneWidget);
      expect(find.bySemanticsLabel('Up 1 point'), findsOneWidget);
      expect(find.text('▼ 21 points'), findsOneWidget);
      expect(find.bySemanticsLabel('Down 21 points'), findsOneWidget);
      expect(find.text('0 points'), findsOneWidget);
      expect(find.textContaining('-'), findsNothing);
    });

    testWidgets('label and amount for a view model', (tester) async {
      await pumpScreen(tester, frame(const SizedBox()));

      expect(PointsText.amount(Points(-150)), '-1.50 points');
      expect(PointsText.amount(Points(-150), unsigned: true), '1.50 points');
      expect(PointsText.label(Points(-150)), '-1.50 points');
      expect(PointsText.label(Points(-150), change: true), 'Down 1.50 points');
      expect(PointsText.label(Points.zero, change: true), '0 points');
      expect(PointsText.changeText(Points(-150)), '▼ 1.50 points');
      expect(PointsText.changeText(Points.whole(20)), '▲ 20 points');
      expect(PointsText.changeText(Points.zero), '0 points');
    });

    testWidgets('keeps the style and alignment it is given', (tester) async {
      await pumpScreen(
        tester,
        frame(
          PointsText(
            Points.whole(5),
            style: const TextStyle(fontSize: 30),
            textAlign: TextAlign.end,
          ),
        ),
      );

      final text = tester.widget<Text>(find.text('5 points'));
      expect(text.style?.fontSize, 30);
      expect(text.textAlign, TextAlign.end);
    });
  });

  group('SideToggle', () {
    testWidgets('reports only a change of side', (tester) async {
      final picked = <MarketSide>[];
      await pumpScreen(
        tester,
        frame(SideToggle(side: MarketSide.yes, onChanged: picked.add)),
      );

      await tester.tap(find.text('Yes'));
      await tester.tap(find.text('No'));
      await tester.pump();

      expect(picked, <MarketSide>[MarketSide.no]);
    });

    testWidgets('the selected side is marked, not only coloured', (
      tester,
    ) async {
      await pumpScreen(
        tester,
        frame(SideToggle(side: MarketSide.no, onChanged: (_) {})),
      );

      const colors = SemanticColors.light;
      expect(find.byIcon(Icons.check), findsOneWidget);
      final button = tester.widget<SegmentedButton<MarketSide>>(
        find.byType(SegmentedButton<MarketSide>),
      );
      expect(button.selected, <MarketSide>{MarketSide.no});
      expect(
        button.style?.backgroundColor?.resolve(<WidgetState>{
          WidgetState.selected,
        }),
        colors.noContainer,
      );
      expect(
        button.style?.foregroundColor?.resolve(<WidgetState>{
          WidgetState.selected,
        }),
        colors.no,
      );
      expect(button.style?.iconColor?.resolve(<WidgetState>{}), isNull);
      expect(
        tester.getSize(find.byType(SegmentedButton<MarketSide>)).height,
        greaterThanOrEqualTo(48),
      );
      await meetsGuidelines(tester);
    });

    testWidgets('Yes takes the Yes colours', (tester) async {
      await pumpScreen(
        tester,
        frame(SideToggle(side: MarketSide.yes, onChanged: (_) {})),
      );

      final button = tester.widget<SegmentedButton<MarketSide>>(
        find.byType(SegmentedButton<MarketSide>),
      );
      expect(
        button.style?.backgroundColor?.resolve(<WidgetState>{
          WidgetState.selected,
        }),
        SemanticColors.light.yesContainer,
      );
      expect(button.style?.backgroundColor?.resolve(<WidgetState>{}), isNull);
      expect(
        button.style?.iconColor?.resolve(<WidgetState>{WidgetState.selected}),
        SemanticColors.light.yes,
      );
    });

    testWidgets('disabled without a callback', (tester) async {
      await pumpScreen(
        tester,
        frame(const SideToggle(side: MarketSide.yes, onChanged: null)),
      );

      final button = tester.widget<SegmentedButton<MarketSide>>(
        find.byType(SegmentedButton<MarketSide>),
      );
      expect(button.onSelectionChanged, isNull);
    });

    testWidgets('fits at 200% text', (tester) async {
      await pumpScreen(
        tester,
        frame(SideToggle(side: MarketSide.yes, onChanged: (_) {})),
        textScale: 2,
      );

      expect(tester.takeException(), isNull);
    });
  });

  group('TradeSummary', () {
    final fill = OrderFill(
      orderId: 'ord_1',
      ticker: 'SAMPLE-CPI-27JAN',
      side: MarketSide.yes,
      contracts: 1250,
      averagePrice: Price(4200),
      cost: Points.whole(525),
      fee: Points.zero,
      maxPayout: Points.whole(1250),
      maxLoss: Points.whole(525),
      filledAt: DateTime.utc(2026, 12, 12),
    );

    testWidgets('an estimate says it is one', (tester) async {
      await pumpScreen(
        tester,
        frame(
          TradeSummary.estimate(
            OrderEstimate.of(Points.whole(25), Price(4300)),
          ),
        ),
      );

      expect(find.text('Shares'), findsOneWidget);
      expect(find.text('58'), findsOneWidget);
      expect(find.text('58 points'), findsOneWidget);
      expect(find.text('24.94 points'), findsOneWidget);
      expect(find.text('0 points'), findsOneWidget);
      expect(
        find.text('Estimates at the current price. The final fill decides.'),
        findsOneWidget,
      );
      await meetsGuidelines(tester);
    });

    testWidgets('a fill shows the server numbers, with no estimate note', (
      tester,
    ) async {
      await pumpScreen(tester, frame(TradeSummary.fill(fill)));

      expect(find.text('1,250'), findsOneWidget);
      expect(find.text('1,250 points'), findsOneWidget);
      expect(find.text('525 points'), findsOneWidget);
      expect(find.textContaining('Estimates'), findsNothing);
    });

    testWidgets('each row reads out as one label and value', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpScreen(tester, frame(TradeSummary.fill(fill)));

      for (final label in <String>[
        'Shares\n1,250',
        'Max payout\n1,250 points',
        'Max loss\n525 points',
        'Fee\n0 points',
      ]) {
        expect(find.bySemanticsLabel(label), findsOneWidget, reason: label);
      }
      handle.dispose();
    });

    testWidgets('fits at 200% text', (tester) async {
      await pumpScreen(
        tester,
        frame(
          TradeSummary.estimate(
            OrderEstimate.of(Points.whole(100000), Price(1)),
          ),
        ),
        textScale: 2,
      );

      expect(tester.takeException(), isNull);
      expect(find.text('1,000,000,000 points'), findsOneWidget);
    });
  });

  group('DetailCard', () {
    testWidgets('each row reads out as one pair, in the words given', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpScreen(
        tester,
        frame(
          const DetailCard(
            rows: <DetailRow>[
              DetailRow('Shares', '58'),
              DetailRow('Profit or loss', '▲ 2 points', valueLabel: 'Up 2'),
            ],
            note: 'A note.',
          ),
        ),
      );

      expect(find.bySemanticsLabel('Shares\n58'), findsOneWidget);
      expect(find.bySemanticsLabel('Profit or loss\nUp 2'), findsOneWidget);
      expect(find.text('▲ 2 points'), findsOneWidget);
      expect(find.text('A note.'), findsOneWidget);
      await meetsGuidelines(tester);
      handle.dispose();
    });

    testWidgets('fits at 200% text without a note', (tester) async {
      await pumpScreen(
        tester,
        frame(
          const DetailCard(
            rows: <DetailRow>[
              DetailRow('Average price per share', '43'),
              DetailRow('Filled', 'Jan 13, 2027 7:55 PM'),
            ],
          ),
        ),
        textScale: 2,
      );

      expect(tester.takeException(), isNull);
      expect(find.text('Jan 13, 2027 7:55 PM'), findsOneWidget);
    });
  });

  group('FailureNote', () {
    testWidgets('says why, on the warning colours, as a live region', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpScreen(
        tester,
        frame(
          node(const FailureNote(failure: TradeRejectedFailure.marketClosed())),
        ),
      );

      final text = find.text('This market is closed to new trades.');
      expect(text, findsOneWidget);
      final context = tester.element(text);
      expect(
        tester.widget<Text>(text).style?.color,
        SemanticColors.of(context).warning,
      );
      expect(
        tester.getSemantics(text),
        matchesSemantics(
          label: 'This market is closed to new trades.',
          isLiveRegion: true,
        ),
      );
      await meetsGuidelines(tester);
      handle.dispose();
    });
  });
}

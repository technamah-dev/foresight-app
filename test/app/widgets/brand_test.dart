import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/widgets/brand.dart';
import 'package:foresight/app/widgets/market_card.dart';
import 'package:foresight/data/models/price.dart';
import 'package:get/get.dart';

import '../../helpers/design_fonts.dart';
import '../../helpers/screen_harness.dart';
import 'market_test_data.dart';

void main() {
  setUpAll(loadDesignFonts);
  tearDown(Get.reset);

  for (final featured in [true, false]) {
    testWidgets(
      'market with featured=$featured is one accessible action at 2x',
      (tester) async {
        var taps = 0;
        await pumpScreen(
          tester,
          Scaffold(
            body: ListView(
              children: [
                const ForesightMark(),
                MarketCard(
                  market: sampleMarket(lastPrice: Price(4213)),
                  featured: featured,
                  onTap: () => taps++,
                ),
              ],
            ),
          ),
          textScale: 2,
        );
        final button = tester.getSemantics(find.byType(InkWell));
        expect(button, isSemantics(isButton: true, hasTapAction: true));
        expect(button.label, contains('42% chance'));
        expect(button.label, contains('Up 3 percentage points'));
        expect(button.label, contains('Yes 41'));
        expect(button.label, contains('No 59'));
        final bar = tester.widget<LinearProgressIndicator>(
          find.byType(LinearProgressIndicator),
        );
        expect(bar.value, .4213);
        await tester.tap(find.text('42% chance'));
        expect(taps, 1);
      },
    );
  }

  testWidgets('a missing chance never draws a loading or zero bar', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      Scaffold(
        body: MarketCard(
          market: sampleMarket(lastPrice: null, yesAsk: null),
          onTap: () {},
        ),
      ),
    );
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });
}

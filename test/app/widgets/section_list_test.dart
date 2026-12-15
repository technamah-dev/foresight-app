import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/widgets/section_list.dart';

import '../../helpers/screen_harness.dart';

void main() {
  testWidgets('only builds rows around the viewport and reaches the footer', (
    tester,
  ) async {
    final built = <int>{};
    await pumpScreen(
      tester,
      Scaffold(
        body: SectionList(
          padding: EdgeInsets.zero,
          header: const [SizedBox(height: 64, child: Text('Header'))],
          itemCount: 1000,
          itemBuilder: (context, index) {
            built.add(index);
            return SizedBox(height: 64, child: Text('Row $index'));
          },
          footer: const [SizedBox(height: 64, child: Text('Footer'))],
        ),
      ),
    );
    expect(find.text('Header'), findsOneWidget);
    expect(built, contains(0));
    expect(built.length, lessThan(30));
    expect(built, isNot(contains(999)));

    final position =
        tester.state<ScrollableState>(find.byType(Scrollable)).position
          ..jumpTo(phoneSize.height);
    await tester.pump();
    expect(built, contains(18));
    expect(built.length, lessThan(40));

    // A long jump may measure intermediate variable-height rows. They
    // should be evicted when the viewport reaches the end.
    position.jumpTo(position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(find.text('Row 999'), findsOneWidget);
    expect(find.text('Footer'), findsOneWidget);
    expect(find.text('Row 0', skipOffstage: false), findsNothing);
    expect(find.text('Row 500', skipOffstage: false), findsNothing);
    expect(
      find.byType(Text, skipOffstage: false).evaluate().length,
      lessThan(30),
    );
  });

  testWidgets('empty data keeps both fixed sections', (tester) async {
    await pumpScreen(
      tester,
      Scaffold(
        body: SectionList(
          padding: EdgeInsets.zero,
          header: const [Text('Header')],
          itemCount: 0,
          itemBuilder: (_, _) => throw StateError('unexpected row'),
          footer: const [Text('Footer')],
        ),
      ),
    );
    expect(find.text('Header'), findsOneWidget);
    expect(find.text('Footer'), findsOneWidget);
  });
}

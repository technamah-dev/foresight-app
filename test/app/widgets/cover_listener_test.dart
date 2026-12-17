import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/widgets/cover_listener.dart';

void main() {
  late RouteObserver<PageRoute<dynamic>> observer;
  late List<String> events;
  late GlobalKey<NavigatorState> navigator;

  setUp(() {
    observer = RouteObserver<PageRoute<dynamic>>();
    events = <String>[];
    navigator = GlobalKey<NavigatorState>();
  });

  Widget listened(String name) => CoverListener(
    observer: observer,
    onCovered: () => events.add('$name covered'),
    onUncovered: () => events.add('$name uncovered'),
    child: Scaffold(body: Text(name)),
  );

  Future<void> pumpApp(WidgetTester tester, {bool withObserver = true}) =>
      tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigator,
          navigatorObservers: <NavigatorObserver>[if (withObserver) observer],
          home: listened('first'),
        ),
      );

  Future<void> push(WidgetTester tester, Widget page) async {
    navigator.currentState!.push(MaterialPageRoute<void>(builder: (_) => page));
    await tester.pumpAndSettle();
  }

  Future<void> pop(WidgetTester tester) async {
    navigator.currentState!.pop();
    await tester.pumpAndSettle();
  }

  testWidgets('a page pushed over it covers it; going back uncovers it', (
    tester,
  ) async {
    await pumpApp(tester);
    await push(tester, listened('second'));
    expect(events, <String>['first covered']);

    await push(tester, const Scaffold(body: Text('third')));
    expect(events, <String>['first covered', 'second covered']);

    await pop(tester);
    await pop(tester);
    expect(events, <String>[
      'first covered',
      'second covered',
      'second uncovered',
      'first uncovered',
    ]);
  });

  testWidgets('a dialog or bottom sheet leaves it uncovered', (tester) async {
    await pumpApp(tester);
    final context = navigator.currentContext!;

    unawaited(
      showDialog<void>(context: context, builder: (_) => const Text('dialog')),
    );
    await tester.pumpAndSettle();
    await pop(tester);

    unawaited(
      showModalBottomSheet<void>(
        context: context,
        builder: (_) => const Text('sheet'),
      ),
    );
    await tester.pumpAndSettle();
    await pop(tester);

    expect(events, isEmpty);
  });

  testWidgets('a covered page that is replaced sends nothing more', (
    tester,
  ) async {
    await pumpApp(tester);
    await push(tester, listened('second'));
    navigator.currentState!.pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => listened('tab')),
      (_) => false,
    );
    await tester.pumpAndSettle();
    await push(tester, const Scaffold(body: Text('detail')));

    expect(events, <String>['first covered', 'second covered', 'tab covered']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('without the observer it does nothing', (tester) async {
    await pumpApp(tester, withObserver: false);
    await push(tester, listened('second'));
    await pop(tester);

    expect(events, isEmpty);
  });

  testWidgets('outside a page route it does nothing', (tester) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: CoverListener(
          observer: observer,
          onCovered: () => events.add('covered'),
          onUncovered: () => events.add('uncovered'),
          child: const Text('bare'),
        ),
      ),
    );

    expect(find.text('bare'), findsOneWidget);
    expect(events, isEmpty);
  });
}

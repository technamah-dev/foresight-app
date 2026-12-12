import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:get/get.dart';

const _first = '/first';
const _second = '/second';
const _third = '/third';

Widget _app() => GetMaterialApp(
  initialRoute: _first,
  getPages: <GetPage<dynamic>>[
    for (final name in <String>[_first, _second, _third])
      GetPage<dynamic>(name: name, page: () => Text('page:$name')),
  ],
  defaultTransition: Transition.noTransition,
  transitionDuration: Duration.zero,
);

void main() {
  const NavigationService navigation = GetNavigationService();

  tearDown(Get.reset);

  group('GetNavigationService', () {
    testWidgets('toNamed pushes the route with its arguments', (tester) async {
      await tester.pumpWidget(_app());

      final popped = navigation.toNamed(_second, arguments: 'ticker');
      await tester.pumpAndSettle();

      expect(find.text('page:$_second'), findsOneWidget);
      expect(Get.currentRoute, _second);
      expect(Get.arguments, 'ticker');

      navigation.back();
      await tester.pumpAndSettle();

      expect(find.text('page:$_first'), findsOneWidget);
      expect(Get.currentRoute, _first);
      expect(await popped, isNull);
    });

    testWidgets('toNamed to the current route completes without pushing', (
      tester,
    ) async {
      await tester.pumpWidget(_app());

      expect(await navigation.toNamed(_first), isNull);
      await tester.pumpAndSettle();

      expect(Get.currentRoute, _first);
      expect(Get.key.currentState!.canPop(), isFalse);
    });

    testWidgets('offAllNamed replaces the whole stack', (tester) async {
      await tester.pumpWidget(_app());
      final pushed = navigation.toNamed(_second);
      await tester.pumpAndSettle();

      final replaced = navigation.offAllNamed(_third, arguments: 7);
      await tester.pumpAndSettle();

      expect(find.text('page:$_third'), findsOneWidget);
      expect(Get.currentRoute, _third);
      expect(Get.arguments, 7);
      expect(Get.key.currentState!.canPop(), isFalse);
      expect(await pushed, isNull);
      expect(replaced, isA<Future<Object?>>());
    });

    testWidgets('offNamed replaces the current page only', (tester) async {
      await tester.pumpWidget(_app());
      unawaited(navigation.toNamed(_second));
      await tester.pumpAndSettle();

      unawaited(navigation.offNamed(_third, arguments: 'fill'));
      await tester.pumpAndSettle();

      expect(find.text('page:$_third'), findsOneWidget);
      expect(Get.arguments, 'fill');
      navigation.back();
      await tester.pumpAndSettle();
      expect(Get.currentRoute, _first);
    });

    testWidgets('offNamed to the current route completes', (tester) async {
      await tester.pumpWidget(_app());

      expect(await navigation.offNamed(_first), isNull);
    });

    testWidgets('backToRoot pops to the bottom page and names it', (
      tester,
    ) async {
      await tester.pumpWidget(_app());
      unawaited(navigation.toNamed(_second));
      await tester.pumpAndSettle();
      unawaited(navigation.toNamed(_third));
      await tester.pumpAndSettle();

      expect(navigation.backToRoot(), _first);
      await tester.pumpAndSettle();

      expect(find.text('page:$_first'), findsOneWidget);
      expect(Get.currentRoute, _first);
      expect(Get.key.currentState!.canPop(), isFalse);
    });

    testWidgets('backToRoot on the bottom page keeps it', (tester) async {
      await tester.pumpWidget(_app());

      expect(navigation.backToRoot(), _first);
      await tester.pumpAndSettle();

      expect(find.text('page:$_first'), findsOneWidget);
    });

    testWidgets('back on the root route keeps it', (tester) async {
      await tester.pumpWidget(_app());

      navigation.back();
      await tester.pumpAndSettle();

      expect(find.text('page:$_first'), findsOneWidget);
      expect(Get.currentRoute, _first);
    });
  });
}

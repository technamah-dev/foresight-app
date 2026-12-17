import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/services/dialog_service.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:get/get.dart';

const _first = '/first';
const _second = '/second';
const _third = '/third';

Widget _app([RouteStack? stack]) => GetMaterialApp(
  initialRoute: _first,
  navigatorObservers: <NavigatorObserver>[?stack],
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

    testWidgets('back closes the page while a message shows', (tester) async {
      await tester.pumpWidget(_app());
      unawaited(navigation.toNamed(_second));
      await tester.pumpAndSettle();

      const GetDialogService().showMessage('saved');
      navigation.back();
      await tester.pumpAndSettle();

      expect(find.text('page:$_first'), findsOneWidget);
      expect(Get.currentRoute, _first);
      expect(find.text('saved'), findsOneWidget);
      await tester.pump(GetDialogService.messageDuration);
      await tester.pumpAndSettle();
      expect(find.text('saved'), findsNothing);
    });

    testWidgets('back on the root route keeps it', (tester) async {
      await tester.pumpWidget(_app());

      navigation.back();
      await tester.pumpAndSettle();

      expect(find.text('page:$_first'), findsOneWidget);
      expect(Get.currentRoute, _first);
    });

    testWidgets('backTo pops to the topmost page with that name', (
      tester,
    ) async {
      final stack = RouteStack();
      final navigation = GetNavigationService(stack);
      await tester.pumpWidget(_app(stack));
      unawaited(navigation.toNamed(_second));
      await tester.pumpAndSettle();
      unawaited(navigation.toNamed(_third));
      await tester.pumpAndSettle();
      expect(stack.names, <String>[_first, _second, _third]);

      expect(navigation.backTo(_second), isTrue);
      await tester.pumpAndSettle();

      expect(find.text('page:$_second'), findsOneWidget);
      expect(Get.currentRoute, _second);
      expect(stack.names, <String>[_first, _second]);
    });

    testWidgets('backTo a page that is not open changes nothing', (
      tester,
    ) async {
      final stack = RouteStack();
      final navigation = GetNavigationService(stack);
      await tester.pumpWidget(_app(stack));
      unawaited(navigation.toNamed(_second));
      await tester.pumpAndSettle();

      expect(navigation.backTo(_third), isFalse);
      await tester.pumpAndSettle();

      expect(Get.currentRoute, _second);
      expect(stack.names, <String>[_first, _second]);
    });

    test("backTo reads the app's stack by default", () {
      expect(navigation.backTo('/not-open'), isFalse);
    });
  });

  group('RouteStack', () {
    testWidgets('follows pages replaced and removed', (tester) async {
      final stack = RouteStack();
      final navigation = GetNavigationService(stack);
      await tester.pumpWidget(_app(stack));
      unawaited(navigation.toNamed(_second));
      await tester.pumpAndSettle();

      unawaited(navigation.offNamed(_third));
      await tester.pumpAndSettle();
      expect(stack.names, <String>[_first, _third]);

      unawaited(navigation.offAllNamed(_second));
      await tester.pumpAndSettle();
      expect(stack.names, <String>[_second]);
      expect(stack.contains(_first), isFalse);
      expect(stack.contains(_second), isTrue);
    });

    testWidgets("a new navigator's first page starts a new stack", (
      tester,
    ) async {
      final stack = RouteStack();
      await tester.pumpWidget(_app(stack));
      unawaited(GetNavigationService(stack).toNamed(_second));
      await tester.pumpAndSettle();

      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(_app(stack));
      await tester.pumpAndSettle();

      expect(stack.names, <String>[_first]);
    });

    test('a replace without a new page removes the old one', () {
      Route<void> page(String name) => PageRouteBuilder<void>(
        settings: RouteSettings(name: name),
        pageBuilder: (_, _, _) => const SizedBox(),
      );
      final first = page(_first);
      final second = page(_second);
      final stack = RouteStack()
        ..didPush(first, null)
        ..didPush(second, first)
        ..didReplace(oldRoute: second);
      expect(stack.names, <String>[_first]);

      stack
        ..didReplace(newRoute: second, oldRoute: page(_third))
        ..didReplace(oldRoute: page(_third));
      expect(stack.names, <String>[_first, _second]);
    });

    test('the app has one', () {
      expect(RouteStack.app, same(RouteStack.app));
    });
  });
}

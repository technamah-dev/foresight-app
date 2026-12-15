import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/theme/app_spacing.dart';
import 'package:foresight/app/theme/app_theme.dart';
import 'package:foresight/app/translations/app_translations.dart';
import 'package:foresight/core/security/biometric_service.dart';
import 'package:foresight/modules/app_lock/app_lock_view.dart';
import 'package:foresight/modules/app_lock/app_lock_view_model.dart';
import 'package:get/get.dart';

import '../../helpers/fake_app_lock_service.dart';
import '../../helpers/screen_harness.dart';

const _title = 'Foresight is locked';
const _message = 'For your security, unlock to continue.';
const _unlock = 'Unlock';
const _lockedOut =
    'Too many attempts. Unlock your device first, then try again.';

/// A lock whose prompt stays open until [gate] completes.
final class _GatedLock extends FakeAppLockService {
  _GatedLock() : super(locked: true);

  final Completer<BiometricResult> gate = Completer<BiometricResult>();

  @override
  Future<BiometricResult> unlock() async {
    unlockCalls++;
    final result = await gate.future;
    if (result == BiometricResult.success) isLocked.value = false;
    return result;
  }
}

void main() {
  late FakeAppLockService lock;
  late int contentTaps;

  setUp(() {
    lock = FakeAppLockService();
    contentTaps = 0;
  });

  tearDown(Get.reset);

  Future<void> pumpApp(WidgetTester tester, {ThemeData? theme}) async {
    Get.put(AppLockViewModel(lock: lock));
    await tester.pumpWidget(
      GetMaterialApp(
        theme: theme,
        translations: AppTranslations(),
        locale: AppTranslations.locale,
        fallbackLocale: AppTranslations.fallbackLocale,
        // As in the app: above the Navigator, with no route of its own.
        builder: (context, child) => AppLockView(child: child!),
        home: Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => contentTaps++,
              child: const Text('Portfolio'),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  FilledButton unlockButton(WidgetTester tester) =>
      tester.widget<FilledButton>(find.byType(FilledButton));

  testWidgets('unlocked: only the app, which takes taps', (tester) async {
    await pumpApp(tester);

    expect(find.text('Portfolio'), findsOneWidget);
    expect(find.text(_title), findsNothing);
    expect(find.byType(FilledButton), findsNothing);

    await tester.tap(find.text('Portfolio'));
    expect(contentTaps, 1);
  });

  testWidgets('locked: the lock screen covers the app', (tester) async {
    lock.isLocked.value = true;
    await pumpApp(tester, theme: AppTheme.light);
    await expectAccessibleScreen(tester);

    expect(find.text(_title), findsOneWidget);
    expect(find.text(_message), findsOneWidget);
    expect(find.widgetWithText(FilledButton, _unlock), findsOneWidget);
    expect(find.text(_lockedOut), findsNothing);

    // Still mounted underneath (it keeps its state) but unreachable.
    expect(find.text('Portfolio'), findsOneWidget);
    await tester.tap(find.text('Portfolio'), warnIfMissed: false);
    expect(contentTaps, 0);
    final guard = tester.widget<IgnorePointer>(
      find
          .descendant(
            of: find.byType(AppLockView),
            matching: find.byType(IgnorePointer),
          )
          .first,
    );
    expect(guard.ignoring, isTrue);
  });

  testWidgets('locked: screen readers do not see the app', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpApp(tester);
    expect(find.semantics.byLabel('Portfolio'), findsOne);

    lock.isLocked.value = true;
    await tester.pump();

    expect(find.semantics.byLabel('Portfolio'), findsNothing);
    expect(find.semantics.byLabel('App locked'), findsOne);
    expect(
      tester.getSemantics(find.text(_title)),
      isSemantics(label: _title, isHeader: true),
    );
    expect(
      tester.getSemantics(find.byType(FilledButton)),
      isSemantics(
        label: _unlock,
        isButton: true,
        hasTapAction: true,
        hasEnabledState: true,
        isEnabled: true,
        isFocusable: true,
      ),
    );
    handle.dispose();
  });

  testWidgets('follows the lock both ways', (tester) async {
    await pumpApp(tester);

    lock.isLocked.value = true;
    await tester.pump();
    expect(find.text(_title), findsOneWidget);

    lock.isLocked.value = false;
    await tester.pump();
    expect(find.text(_title), findsNothing);
    await tester.tap(find.text('Portfolio'));
    expect(contentTaps, 1);
  });

  testWidgets('Unlock asks the service and reveals the app', (tester) async {
    lock.isLocked.value = true;
    await pumpApp(tester);

    await tester.tap(find.text(_unlock));
    await tester.pump();

    expect(lock.unlockCalls, 1);
    expect(find.text(_title), findsNothing);
    await tester.tap(find.text('Portfolio'));
    expect(contentTaps, 1);
  });

  testWidgets('shows the error after a failed attempt', (tester) async {
    lock
      ..isLocked.value = true
      ..unlockResult = BiometricResult.lockedOut;
    await pumpApp(tester);

    await tester.tap(find.text(_unlock));
    await tester.pump();

    expect(find.text(_lockedOut), findsOneWidget);
    expect(find.text(_title), findsOneWidget);
  });

  testWidgets('the button is disabled while the prompt is open', (
    tester,
  ) async {
    final gated = _GatedLock();
    lock = gated;
    await pumpApp(tester);

    await tester.tap(find.text(_unlock));
    await tester.pump();
    expect(unlockButton(tester).onPressed, isNull);

    await tester.tap(find.text(_unlock), warnIfMissed: false);
    expect(gated.unlockCalls, 1);

    gated.gate.complete(BiometricResult.cancelled);
    await tester.pump();
    expect(unlockButton(tester).onPressed, isNotNull);
  });

  testWidgets('the button is full width and at least 44 px tall', (
    tester,
  ) async {
    lock.isLocked.value = true;
    await pumpApp(tester);

    final size = tester.getSize(find.byType(FilledButton));

    final screenWidth =
        tester.view.physicalSize.width / tester.view.devicePixelRatio;
    expect(size.height, greaterThanOrEqualTo(52));
    expect(size.width, screenWidth - 2 * AppSpacing.screenHorizontal);
  });

  testWidgets('fits a 390 x 844 phone at 200% text, error included', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    lock
      ..isLocked.value = true
      ..unlockResult = BiometricResult.lockedOut;
    await pumpApp(tester);
    await tester.tap(find.text(_unlock));
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(
      MediaQuery.textScalerOf(tester.element(find.text(_title))).scale(14),
      28,
    );
    expect(find.text(_lockedOut), findsOneWidget);

    await tester.ensureVisible(find.text(_unlock));
    await tester.pump();
    await tester.tap(find.text(_unlock));
    expect(lock.unlockCalls, 2);
  });

  testWidgets('takes its colours from the theme', (tester) async {
    const surface = Color(0xFF0E1A26);
    const primary = Color(0xFF3355FF);
    const onSurface = Color(0xFFF0F0F0);
    const onSurfaceVariant = Color(0xFFB0B8C0);
    const error = Color(0xFFFF5566);
    lock
      ..isLocked.value = true
      ..unlockResult = BiometricResult.failed;
    await pumpApp(
      tester,
      theme: ThemeData(
        colorScheme: const ColorScheme.dark(
          surface: surface,
          primary: primary,
          onSurface: onSurface,
          onSurfaceVariant: onSurfaceVariant,
          error: error,
        ),
      ),
    );
    await tester.tap(find.text(_unlock));
    await tester.pump();

    Color? colourOf(String text) =>
        tester.widget<Text>(find.text(text)).style?.color;

    final screen = tester.widget<Material>(
      find
          .ancestor(of: find.text(_title), matching: find.byType(Material))
          .first,
    );
    expect(screen.color, surface);
    expect(tester.widget<Icon>(find.byIcon(Icons.lock_outline)).color, primary);
    expect(colourOf(_title), onSurface);
    expect(colourOf(_message), onSurfaceVariant);
    expect(colourOf("We couldn't confirm it's you. Try again."), error);
  });
}

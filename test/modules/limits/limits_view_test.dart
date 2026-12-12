import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/startup/session_reminder_service.dart';
import 'package:foresight/app/widgets/state_views.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/services/dialog_service.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/models/limits.dart';
import 'package:foresight/data/repositories/limits_repository.dart';
import 'package:foresight/modules/limits/limits_binding.dart';
import 'package:foresight/modules/limits/limits_view.dart';
import 'package:foresight/modules/limits/limits_view_model.dart';
import 'package:get/get.dart';

import '../../helpers/fake_dialog_service.dart';
import '../../helpers/fake_engagement_repositories.dart';
import '../../helpers/fake_session_reminder_service.dart';
import '../../helpers/screen_harness.dart';

/// Reads only when [answer] completes.
class _SlowRead extends FakeLimitsRepository {
  final Completer<Result<Limits>> answer = Completer<Result<Limits>>();
  int reads = 0;

  @override
  Future<Result<Limits>> limits() {
    reads++;
    return answer.future;
  }
}

void main() {
  late FakeLimitsRepository limits;
  late FakeSessionReminderService reminders;
  late FakeDialogService dialog;

  setUp(() {
    limits = FakeLimitsRepository();
    reminders = FakeSessionReminderService();
    dialog = FakeDialogService();
  });

  tearDown(Get.reset);

  Future<void> open(WidgetTester tester, {double textScale = 1}) async {
    Get.put<LimitsViewModel>(
      LimitsViewModel(limits: limits, reminders: reminders, dialog: dialog),
    );
    await pumpScreen(tester, const LimitsView(), textScale: textScale);
    await tester.pump();
  }

  int? groupValue(WidgetTester tester) =>
      tester.widget<RadioGroup<int>>(find.byType(RadioGroup<int>)).groupValue;

  testWidgets('session reminders: Off and every few minutes', (tester) async {
    final handle = tester.ensureSemantics();
    await open(tester);

    expect(find.text('Limits'), findsOneWidget);
    expect(find.text('Session reminders'), findsOneWidget);
    expect(
      find.text(
        "We'll tell you how long you've been here, so you can take a break.",
      ),
      findsOneWidget,
    );
    for (final label in <String>[
      'Off',
      'Every 15 minutes',
      'Every 30 minutes',
      'Every 60 minutes',
    ]) {
      expect(find.text(label), findsOneWidget);
    }
    expect(groupValue(tester), LimitsViewModel.off);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    handle.dispose();
  });

  testWidgets('a tap saves the choice', (tester) async {
    await open(tester);

    await tester.tap(find.text('Every 30 minutes'));
    await tester.pump();

    expect(limits.saved, <int?>[30]);
    expect(reminders.told.last, 30);
    expect(groupValue(tester), 30);
  });

  testWidgets('every minute reads as such', (tester) async {
    limits = FakeLimitsRepository(
      const Limits(sessionReminderMinutes: 1, reminderOptions: <int>[1]),
    );
    await open(tester);

    expect(find.text('Every minute'), findsOneWidget);
    expect(groupValue(tester), 1);
  });

  testWidgets('loading, then a failure that can be retried', (tester) async {
    final slow = _SlowRead();
    limits = slow;
    await open(tester);
    expect(find.byType(LoadingView), findsOneWidget);

    slow.answer.complete(const Err<Limits>(NetworkFailure()));
    await tester.pump();
    expect(find.byType(ErrorView), findsOneWidget);

    await tester.tap(find.text('Try again'));
    await tester.pump();
    expect(slow.reads, 2);
    expect(find.byType(ErrorView), findsOneWidget);
  });

  testWidgets('fits at 200% text', (tester) async {
    await open(tester, textScale: 2);

    await tester.scrollUntilVisible(find.text('Every 60 minutes'), 120);

    expect(tester.takeException(), isNull);
  });

  testWidgets('LimitsBinding registers the view model', (tester) async {
    Get
      ..put<LimitsRepository>(limits)
      ..put<SessionReminderService>(reminders)
      ..put<DialogService>(dialog);
    LimitsBinding().dependencies();

    expect(Get.find<LimitsViewModel>().saving.value, isFalse);
  });
}

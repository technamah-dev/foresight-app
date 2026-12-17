import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/widgets/state_views.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/services/analytics_service.dart';
import 'package:foresight/core/services/dialog_service.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/models/referrals.dart';
import 'package:foresight/data/repositories/referrals_repository.dart';
import 'package:foresight/modules/referral/referral_binding.dart';
import 'package:foresight/modules/referral/referral_view.dart';
import 'package:foresight/modules/referral/referral_view_model.dart';
import 'package:get/get.dart';

import '../../helpers/fake_dialog_service.dart';
import '../../helpers/fake_engagement_repositories.dart';
import '../../helpers/recording_analytics_service.dart';
import '../../helpers/screen_harness.dart';
import 'referral_view_model_test.dart' show friendsBoard;

/// Answers the leaderboard only when [answer] completes.
class _SlowBoard extends FakeReferralsRepository {
  final Completer<Result<Leaderboard>> answer =
      Completer<Result<Leaderboard>>();

  @override
  Future<Result<Leaderboard>> leaderboard() => answer.future;
}

void main() {
  late FakeReferralsRepository referrals;
  late FakeDialogService dialog;
  late List<String> copied;

  setUp(() {
    referrals = FakeReferralsRepository(
      summaryResult: const Ok<ReferralSummary>(
        ReferralSummary(
          code: 'SAMPLE7',
          joinedCount: 2,
          rewardNote: 'A note from the server.',
        ),
      ),
      boardResult: Ok<Leaderboard>(friendsBoard()),
    );
    dialog = FakeDialogService();
    copied = <String>[];
  });

  tearDown(Get.reset);

  Future<void> open(WidgetTester tester, {double textScale = 1}) async {
    Get.put<ReferralViewModel>(
      ReferralViewModel(
        referrals: referrals,
        dialog: dialog,
        analytics: RecordingAnalyticsService(),
        copy: (text) async => copied.add(text),
      ),
    );
    await pumpScreen(tester, const ReferralView(), textScale: textScale);
    await tester.pump();
  }

  Future<void> reveal(WidgetTester tester, Finder finder) =>
      tester.scrollUntilVisible(
        finder,
        120,
        scrollable: find.byType(Scrollable).first,
      );

  for (final scale in <double>[1, 2]) {
    testWidgets('a failed refresh keeps the screen at ${scale}x text', (
      tester,
    ) async {
      await open(tester, textScale: scale);
      referrals.boardResult = const Err<Leaderboard>(NetworkFailure());
      await tester.tap(find.byTooltip('Refresh friends'));
      await tester.pumpAndSettle();

      expect(find.text('This may be out of date.'), findsOneWidget);
      expect(find.text('SAMPLE7'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await expectAccessibleScreen(tester);

      referrals.boardResult = Ok<Leaderboard>(friendsBoard());
      await tester.fling(
        find.byType(Scrollable).first,
        const Offset(0, 400),
        1000,
      );
      await tester.pumpAndSettle();
      expect(find.text('This may be out of date.'), findsNothing);
    });
  }

  testWidgets('the code, the note, a friend code field and the board', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await open(tester);

    expect(find.text('Invite friends'), findsOneWidget);
    expect(find.text('SAMPLE7'), findsOneWidget);
    expect(find.text('2 friends joined with your code.'), findsOneWidget);
    expect(find.text('A note from the server.'), findsOneWidget);
    expect(find.text("Have a friend's code?"), findsOneWidget);
    await reveal(tester, find.text('Friends leaderboard'));
    await reveal(tester, find.bySemanticsLabel(RegExp('^Not ranked yet')));
    expect(
      find.bySemanticsLabel(
        'Rank 1. Friend A. Forecast score 0.12. 5 resolved forecasts',
      ),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(
        'Rank 2. You. Forecast score 0.16. 1 resolved forecast',
      ),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(
        'Not ranked yet. A friend. No score yet. 0 resolved forecasts',
      ),
      findsOneWidget,
    );
    await expectAccessibleScreen(tester);
    handle.dispose();
  });

  testWidgets('alone, with nobody joined and no note', (tester) async {
    referrals
      ..summaryResult = const Ok<ReferralSummary>(
        ReferralSummary(code: 'SAMPLE7', joinedCount: 1),
      )
      ..boardResult = const Ok<Leaderboard>(Leaderboard(<LeaderboardEntry>[]));
    await open(tester);

    expect(find.text('1 friend joined with your code.'), findsOneWidget);
    await reveal(tester, find.text('Your score is hidden from friends.'));
    expect(find.text('A note from the server.'), findsNothing);
  });

  testWidgets('Copy copies the code', (tester) async {
    await open(tester);

    await tester.tap(find.text('Copy'));
    await tester.pump();

    expect(copied, <String>['SAMPLE7']);
    expect(dialog.messages, <String>['referral.copied']);
  });

  testWidgets("Redeem sends the friend's code", (tester) async {
    await open(tester);

    await tester.enterText(find.byType(TextField), 'friend7');
    await reveal(tester, find.text('Redeem'));
    await tester.tap(find.text('Redeem'));
    await tester.pump();

    expect(referrals.redeemed, <String>['FRIEND7']);
    expect(dialog.messages, <String>['referral.redeemed']);
  });

  testWidgets('the keyboard done key redeems too', (tester) async {
    await open(tester);

    await tester.enterText(find.byType(TextField), 'FRIEND7');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();

    expect(referrals.redeemed, <String>['FRIEND7']);
  });

  testWidgets('a failure offers a retry', (tester) async {
    referrals.summaryResult = const Err<ReferralSummary>(NetworkFailure());
    await open(tester);
    expect(find.byType(ErrorView), findsOneWidget);

    referrals.summaryResult = null;
    await tester.tap(find.text('Try again'));
    await tester.pump();

    expect(find.text('SAMPLE7'), findsOneWidget);
  });

  testWidgets('loading shows the loading view', (tester) async {
    final slow = _SlowBoard();
    referrals = slow;
    await open(tester);

    expect(find.byType(LoadingView), findsOneWidget);
    slow.answer.complete(Ok<Leaderboard>(friendsBoard()));
    await tester.pump();
    expect(find.text('SAMPLE7'), findsOneWidget);
  });

  testWidgets('fits at 200% text', (tester) async {
    await open(tester, textScale: 2);

    await reveal(tester, find.bySemanticsLabel(RegExp('^Not ranked yet')));

    expect(tester.takeException(), isNull);
  });

  testWidgets('by default, Copy puts the code on the clipboard', (
    tester,
  ) async {
    final calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        calls.add(call);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    Get
      ..put<ReferralsRepository>(referrals)
      ..put<DialogService>(dialog)
      ..put<AnalyticsService>(RecordingAnalyticsService());
    ReferralBinding().dependencies();
    final viewModel = Get.find<ReferralViewModel>()..onReady();
    await tester.pump();

    await viewModel.copyCode();

    final setData = calls.singleWhere(
      (call) => call.method == 'Clipboard.setData',
    );
    expect(setData.arguments, <String, Object?>{'text': 'SAMPLE7'});
    viewModel.onClose();
  });
}

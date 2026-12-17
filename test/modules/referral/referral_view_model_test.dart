import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/errors/app_exception.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/services/analytics_service.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/datasources/mock/mock_referrals.dart';
import 'package:foresight/data/models/practice.dart';
import 'package:foresight/data/models/referrals.dart';
import 'package:foresight/modules/referral/referral_view_model.dart';

import '../../helpers/fake_dialog_service.dart';
import '../../helpers/fake_engagement_repositories.dart';
import '../../helpers/fake_session_manager.dart';
import '../../helpers/recording_analytics_service.dart';

/// A board with a friend, the user, and a friend with no score yet.
Leaderboard friendsBoard() => Leaderboard(<LeaderboardEntry>[
  LeaderboardEntry(
    rank: 1,
    displayName: 'Friend A',
    brier: Brier.parse('0.12', 'brier'),
    resolvedCount: 5,
    isYou: false,
  ),
  LeaderboardEntry(
    rank: 2,
    displayName: 'Sample Trader',
    brier: Brier.parse('0.16', 'brier'),
    resolvedCount: 1,
    isYou: true,
  ),
  const LeaderboardEntry(resolvedCount: 0, isYou: false),
], sharing: true);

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
  late RecordingAnalyticsService analytics;
  late List<String> copied;

  setUp(() {
    referrals = FakeReferralsRepository();
    dialog = FakeDialogService();
    analytics = RecordingAnalyticsService();
    copied = <String>[];
  });

  ReferralViewModel make({Future<void> Function(String text)? copy}) =>
      ReferralViewModel(
        referrals: referrals,
        dialog: dialog,
        analytics: analytics,
        copy: copy ?? (text) async => copied.add(text),
      );

  Future<ReferralViewModel> ready() async {
    final viewModel = make()..onReady();
    await pumpEventQueue();
    return viewModel;
  }

  InviteData shown(ReferralViewModel viewModel) =>
      (viewModel.state.value as ViewData<InviteData>).data;

  test(
    'failed change reads back the confirmed state and allows retry',
    () async {
      referrals.sharingFailure = const NetworkFailure();
      final model = await ready();
      addTearDown(model.onClose);
      await model.changeSharing(sharing: true);
      expect(dialog.messages, [const NetworkFailure().messageKey]);
      expect(shown(model).board.sharing, isFalse);
      referrals.sharingFailure = null;
      await model.changeSharing(sharing: true);
      expect(shown(model).board.sharing, isTrue);
      await model.changeSharing(sharing: false);
      expect(shown(model).board.sharing, isFalse);
    },
  );

  test('demo sharing resets when a new session begins', () async {
    final session = FakeSessionManager();
    addTearDown(session.close);
    referrals.boardResult = Ok(friendsBoard());
    final demo = MockReferrals(session, referrals);
    Future<Leaderboard> current() async =>
        (await demo.leaderboard() as Ok<Leaderboard>).value;
    expect((await current()).sharing, isFalse);
    await demo.setSharing(sharing: true);
    expect((await current()).isAlone, isFalse);
    session.sessionGeneration++;
    expect((await current()).sharing, isFalse);
    expect((await current()).entries, isEmpty);
  });

  test(
    'cancel leaves the invite intact and duplicate taps replace once',
    () async {
      final model = await ready();
      addTearDown(model.onClose);
      dialog.confirmAnswer = false;
      await model.replaceCode();
      expect(referrals.replacements, isEmpty);
      expect(shown(model).summary.code, 'SAMPLE7');
      dialog.confirmAnswer = true;
      await Future.wait([
        model.replaceCode(),
        model.replaceCode(),
        model.copyCode(),
      ]);
      expect(referrals.replacements, ['SAMPLE7']);
      expect(copied, isEmpty);
      expect(shown(model).summary.code, 'NEWCODE7');
      await model.copyCode();
      expect(copied, ['NEWCODE7']);
    },
  );

  test('unconfirmed replacement reloads the latest summary', () async {
    final model = await ready();
    addTearDown(model.onClose);
    referrals
      ..replaceFailure = const NetworkFailure()
      ..summaryResult = const Ok(
        ReferralSummary(code: 'SERVER7', joinedCount: 3),
      );
    await model.replaceCode();
    expect(shown(model).summary.code, 'SERVER7');
    expect(dialog.messages, [const NetworkFailure().messageKey]);
    expect(model.busy, isFalse);
  });

  test('demo replacement is session scoped and safe to retry', () async {
    final session = FakeSessionManager();
    addTearDown(session.close);
    final demo = MockReferrals(session, referrals);
    final first = await demo.replaceCode('SAMPLE7') as Ok<ReferralSummary>;
    expect(first.value.code, isNot('SAMPLE7'));
    expect(await demo.redeem('SAMPLE7'), isA<Err<void>>());
    expect(
      (await demo.replaceCode('SAMPLE7') as Ok<ReferralSummary>).value.code,
      first.value.code,
    );
    session.sessionGeneration++;
    expect((await demo.summary() as Ok<ReferralSummary>).value.code, 'SAMPLE7');
  });

  group('load', () {
    test('shows the code and the board', () async {
      referrals.boardResult = Ok<Leaderboard>(friendsBoard());

      final viewModel = await ready();

      expect(shown(viewModel).summary.code, 'SAMPLE7');
      expect(shown(viewModel).board.entries, hasLength(3));
    });

    test('either failing fails the screen, and can be retried', () async {
      referrals.summaryResult = const Err<ReferralSummary>(NetworkFailure());
      final viewModel = await ready();
      expect(viewModel.state.value, isA<ViewFailure<InviteData>>());

      referrals
        ..summaryResult = null
        ..boardResult = const Err<Leaderboard>(ServerFailure());
      await viewModel.load();
      expect(
        (viewModel.state.value as ViewFailure<InviteData>).failure,
        isA<ServerFailure>(),
      );

      referrals.boardResult = null;
      await viewModel.load();
      expect(viewModel.state.value, isA<ViewData<InviteData>>());
    });

    test('closed: no load, and a late answer is dropped', () async {
      make()
        ..onClose()
        ..onReady();
      final slow = _SlowBoard();
      referrals = slow;
      final viewModel = make()
        ..onReady()
        ..onClose();
      slow.answer.complete(Ok<Leaderboard>(friendsBoard()));
      await pumpEventQueue();

      expect(viewModel.state.value, isA<ViewLoading<InviteData>>());
    });

    test('how many joined', () {
      expect(ReferralViewModel.joinedKey(0), 'referral.joined_none');
      expect(ReferralViewModel.joinedKey(1), 'referral.joined_one');
      expect(ReferralViewModel.joinedKey(2), 'referral.joined_many');
    });
  });

  group('copyCode', () {
    test('copies the code; analytics never gets it', () async {
      final viewModel = await ready();

      await viewModel.copyCode();

      expect(copied, <String>['SAMPLE7']);
      expect(analytics.events.single, isA<InviteCodeCopied>());
      expect(analytics.events.single.parameters, isEmpty);
      expect(dialog.messages, <String>['referral.copied']);
    });

    test('nothing to copy before the code shows', () async {
      await make().copyCode();

      expect(copied, isEmpty);
    });

    test('a failed copy says so', () async {
      final viewModel = make(copy: (_) async => throw StateError('no'))
        ..onReady();
      await pumpEventQueue();

      await viewModel.copyCode();

      expect(dialog.messages, <String>['referral.copy_failed']);
      expect(analytics.events, isEmpty);
    });

    test('closed while copying: nothing more', () async {
      final done = Completer<void>();
      final failed = Completer<void>();
      var calls = 0;
      final viewModel = make(
        copy: (_) => calls++ == 0 ? done.future : failed.future,
      )..onReady();
      await pumpEventQueue();

      final copying = viewModel.copyCode();
      final failing = viewModel.copyCode();
      viewModel.onClose();
      done.complete();
      failed.completeError(StateError('no'));
      await copying;
      await failing;

      expect(dialog.messages, isEmpty);
      expect(analytics.events, isEmpty);
    });
  });

  group('redeem', () {
    test(
      "a friend's code: redeemed, cleared, and the board is read again",
      () async {
        final viewModel = await ready();
        expect(shown(viewModel).board.isAlone, isTrue);
        referrals.boardResult = Ok<Leaderboard>(friendsBoard());

        viewModel.friendCode.text = ' friend7 ';
        await viewModel.redeem();

        expect(referrals.redeemed, <String>['FRIEND7']);
        expect(viewModel.friendCode.text, isEmpty);
        expect(analytics.events.single, isA<ReferralRedeemed>());
        expect(dialog.messages, <String>['referral.redeemed']);
        expect(shown(viewModel).board.isAlone, isFalse);
        expect(viewModel.redeeming.value, isFalse);
      },
    );

    test('a board that fails to load again stays as it was', () async {
      final viewModel = await ready();
      referrals.boardResult = const Err<Leaderboard>(NetworkFailure());

      viewModel.friendCode.text = 'FRIEND7';
      await viewModel.redeem();

      expect(shown(viewModel).board.isAlone, isTrue);
    });

    test('malformed or own codes are never sent', () async {
      final viewModel = await ready();

      viewModel.friendCode.text = 'abc';
      await viewModel.redeem();
      viewModel.friendCode.text = 'sample7';
      await viewModel.redeem();

      expect(referrals.redeemed, isEmpty);
      expect(dialog.messages, <String>[
        'referral.code_invalid',
        'failure.own_code',
      ]);
    });

    test('a refused code shows why and stays in the field', () async {
      referrals.redeemFailure = RefusedFailure(Refusal.alreadyRedeemed);
      final viewModel = await ready();

      viewModel.friendCode.text = 'FRIEND7';
      await viewModel.redeem();

      expect(dialog.messages, <String>['failure.already_redeemed']);
      expect(viewModel.friendCode.text, 'FRIEND7');
      expect(analytics.events, isEmpty);
    });

    test('before the screen shows, or while busy: nothing', () async {
      await make().redeem();
      final viewModel = await ready();
      viewModel
        ..friendCode.text = 'FRIEND7'
        ..redeeming.value = true;

      await viewModel.redeem();

      expect(referrals.redeemed, isEmpty);
    });

    test('closed while redeeming: nothing more', () async {
      final viewModel = await ready();
      viewModel.friendCode.text = 'FRIEND7';

      final redeeming = viewModel.redeem();
      viewModel.onClose();
      await redeeming;

      expect(dialog.messages, isEmpty);
    });

    test('closed while the board is read again: kept as it was', () async {
      final slow = _SlowBoard();
      referrals = slow;
      final viewModel = make()..onReady();
      slow.answer.complete(
        const Ok<Leaderboard>(Leaderboard(<LeaderboardEntry>[])),
      );
      await pumpEventQueue();
      expect(viewModel.state.value, isA<ViewData<InviteData>>());

      viewModel.friendCode.text = 'FRIEND7';
      final redeeming = viewModel.redeem();
      await pumpEventQueue();
      viewModel.onClose();
      await redeeming;

      expect(shown(viewModel).board.isAlone, isTrue);
    });
  });

  group('refresh keeps what is on screen (Sprint 18)', () {
    test('a failed refresh keeps the code and board, marked stale', () async {
      final viewModel = await ready();
      addTearDown(viewModel.onClose);
      referrals.boardResult = const Err<Leaderboard>(NetworkFailure());
      final refresh = viewModel.reload();
      expect(viewModel.state.value, isA<ViewData<InviteData>>());
      await refresh;

      expect(shown(viewModel).summary.code, 'SAMPLE7');
      expect(viewModel.stale.value, isTrue);

      referrals.boardResult = Ok<Leaderboard>(friendsBoard());
      await viewModel.reload();
      expect(viewModel.stale.value, isFalse);
      expect(shown(viewModel).board.entries, hasLength(3));
    });

    test(
      'a failed read-back after a failed write still replaces the screen',
      () async {
        final viewModel = await ready();
        addTearDown(viewModel.onClose);
        referrals
          ..sharingFailure = const NetworkFailure()
          ..boardResult = const Err<Leaderboard>(NetworkFailure());
        await viewModel.changeSharing(sharing: true);

        expect(viewModel.state.value, isA<ViewFailure<InviteData>>());
        expect(viewModel.stale.value, isFalse);
      },
    );

    test('with nothing loaded yet, a failed refresh shows the error', () async {
      referrals.summaryResult = const Err<ReferralSummary>(NetworkFailure());
      final viewModel = await ready();
      addTearDown(viewModel.onClose);
      await viewModel.reload();

      expect(viewModel.state.value, isA<ViewFailure<InviteData>>());
      expect(viewModel.stale.value, isFalse);
    });
  });
}

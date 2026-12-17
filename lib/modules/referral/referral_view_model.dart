import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:foresight/core/services/analytics_service.dart';
import 'package:foresight/core/services/dialog_service.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/referrals.dart';
import 'package:foresight/data/repositories/referrals_repository.dart';
import 'package:get/get.dart';

/// What Invite friends shows: the user's code and the friends leaderboard.
typedef InviteData = ({ReferralSummary summary, Leaderboard board});

Future<void> _toClipboard(String text) =>
    Clipboard.setData(ClipboardData(text: text));

/// Invite friends (Sprint 5 spec §4): the code with Copy, how many friends
/// joined with it, the server's reward note, redeeming a friend's code and
/// the friends leaderboard. Nothing here is a reward the app invents (S5-4).
class ReferralViewModel extends GetxController {
  ReferralViewModel({
    required this._referrals,
    required this._dialog,
    required this._analytics,
    this._copy = _toClipboard,
  });

  final ReferralsRepository _referrals;
  final DialogService _dialog;
  final AnalyticsService _analytics;
  final Future<void> Function(String text) _copy;

  final Rx<ViewState<InviteData>> state = Rx<ViewState<InviteData>>(
    const ViewLoading<InviteData>(),
  );

  /// A friend's code, as typed.
  final TextEditingController friendCode = TextEditingController();

  /// While a code is redeemed, Redeem waits.
  final RxBool redeeming = false.obs;

  var _closed = false;
  var _generation = 0;

  /// The key for how many friends joined with the code; `@count` fills in.
  static String joinedKey(int count) => switch (count) {
    0 => 'referral.joined_none',
    1 => 'referral.joined_one',
    _ => 'referral.joined_many',
  };

  @override
  void onReady() {
    super.onReady();
    if (!_closed) unawaited(load());
  }

  @override
  void onClose() {
    _closed = true;
    friendCode.dispose();
    super.onClose();
  }

  InviteData? get _data => switch (state.value) {
    ViewData(:final data) => data,
    _ => null,
  };

  Future<void> load() async {
    final generation = ++_generation;
    state.value = const ViewLoading<InviteData>();
    final summaryAnswer = _referrals.summary();
    final boardAnswer = _referrals.leaderboard();
    final summary = await summaryAnswer;
    final board = await boardAnswer;
    if (_closed || generation != _generation) return;
    state.value = switch ((summary, board)) {
      (Ok(value: final summary), Ok(value: final board)) =>
        ViewData<InviteData>((summary: summary, board: board)),
      (Err(:final failure), _) ||
      (_, Err(:final failure)) => ViewFailure<InviteData>(failure),
    };
  }

  Future<void> copyCode() async {
    final data = _data;
    if (data == null) return;
    try {
      await _copy(data.summary.code);
    } on Object {
      if (!_closed) _dialog.showMessage('referral.copy_failed');
      return;
    }
    if (_closed) return;
    // Never the code itself: it identifies the user.
    _analytics.track(const InviteCodeCopied());
    _dialog.showMessage('referral.copied');
  }

  Future<void> redeem() async {
    final data = _data;
    if (data == null || redeeming.value) return;
    final code = ReferralCode.normalize(friendCode.text);
    if (code == null) {
      _dialog.showMessage('referral.code_invalid');
      return;
    }
    if (code == data.summary.code) {
      _dialog.showMessage('failure.own_code');
      return;
    }
    redeeming.value = true;
    final result = await _referrals.redeem(code);
    if (_closed) return;
    redeeming.value = false;
    switch (result) {
      case Ok():
        friendCode.clear();
        _analytics.track(const ReferralRedeemed());
        _dialog.showMessage('referral.redeemed');
        await _refreshBoard();
      case Err(:final failure):
        _dialog.showMessage(failure.messageKey);
    }
  }

  /// The new friend shows on the board; a failure keeps the old board.
  Future<void> _refreshBoard() async {
    final generation = _generation;
    final result = await _referrals.leaderboard();
    if (_closed || generation != _generation) return;
    final data = _data;
    if (data == null) return;
    if (result case Ok(:final value)) {
      state.value = ViewData<InviteData>((summary: data.summary, board: value));
    }
  }
}

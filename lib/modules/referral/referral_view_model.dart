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

  final RxBool savingSharing = false.obs;
  final RxBool replacing = false.obs;

  bool get busy => replacing.value || redeeming.value || savingSharing.value;

  Future<void> replaceCode() async {
    final data = _data;
    if (_closed || busy || data == null) return;
    replacing.value = true;
    try {
      final confirmed = await _dialog.confirm(
        titleKey: 'referral.replace_title',
        messageKey: 'referral.replace_hint',
        confirmKey: 'referral.replace',
        destructive: true,
      );
      if (_closed || !confirmed) return;
      final result = await _referrals.replaceCode(data.summary.code);
      if (_closed) return;
      switch (result) {
        case Ok(:final value):
          state.value = ViewData<InviteData>((
            summary: value,
            board: data.board,
          ));
          _dialog.showMessage('referral.replaced');
        case Err(:final failure):
          _dialog.showMessage(failure.messageKey);
          // A response may have been lost after the server committed.
          replacing.value = false;
          await load();
      }
    } finally {
      if (!_closed) replacing.value = false;
    }
  }

  Future<void> changeSharing({required bool sharing}) async {
    final data = _data;
    if (_closed || data == null || busy || data.board.sharing == sharing) {
      return;
    }
    savingSharing.value = true;
    final generation = ++_generation;
    final result = await _referrals.setSharing(sharing: sharing);
    if (_closed || generation != _generation) return;
    savingSharing.value = false;
    switch (result) {
      case Ok(:final value):
        state.value = ViewData<InviteData>((
          summary: data.summary,
          board: value,
        ));
      case Err(:final failure):
        // A lost response can follow a successful write. Read back the
        // server state instead of promising a privacy change.
        _dialog.showMessage(failure.messageKey);
        await load();
    }
  }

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

  /// A refresh failed: the code and leaderboard shown may be out of date.
  final RxBool stale = false.obs;

  /// The code and the leaderboard, replacing the screen. Retry and the
  /// read-back after a failed write use it, so a privacy setting is never
  /// shown from old data.
  Future<void> load() => _load(keep: false);

  /// The refresh button and pull to refresh: a failure keeps what is on
  /// screen and marks it stale (Sprint 18 spec T2).
  Future<void> reload() => _load(keep: true);

  Future<void> _load({required bool keep}) async {
    if (_closed || busy) return;
    final generation = ++_generation;
    final keeping = keep && state.value is ViewData<InviteData>;
    if (!keeping) state.value = const ViewLoading<InviteData>();
    final summaryAnswer = _referrals.summary();
    final boardAnswer = _referrals.leaderboard();
    final summary = await summaryAnswer;
    final board = await boardAnswer;
    if (_closed || generation != _generation) return;
    switch ((summary, board)) {
      case (Ok(value: final summary), Ok(value: final board)):
        stale.value = false;
        state.value = ViewData<InviteData>((summary: summary, board: board));
      case (Err(:final failure), _) || (_, Err(:final failure)):
        stale.value = keeping;
        if (!keeping) state.value = ViewFailure<InviteData>(failure);
    }
  }

  Future<void> copyCode() async {
    final data = _data;
    if (data == null || replacing.value || _closed) return;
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
    if (_closed || data == null || busy) return;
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
    switch (result) {
      case Ok():
        friendCode.clear();
        _analytics.track(const ReferralRedeemed());
        _dialog.showMessage('referral.redeemed');
        await _refreshBoard();
      case Err(:final failure):
        _dialog.showMessage(failure.messageKey);
    }
    if (!_closed) redeeming.value = false;
  }

  /// Recheck mutual sharing after redemption.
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

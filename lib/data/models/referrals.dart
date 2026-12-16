/// Invite friends (Sprint 5 spec §3): the user's code and the friends
/// leaderboard. A reward, if there ever is one, is the server's copy (S5-4).
library;

import 'package:foresight/data/models/json_reader.dart';
import 'package:foresight/data/models/practice.dart';

/// A referral code: 6 to 12 capital letters and digits.
abstract final class ReferralCode {
  static const int minLength = 6;
  static const int maxLength = 12;
  static final RegExp _code = RegExp('^[A-Z0-9]{$minLength,$maxLength}\$');

  static bool isValid(String code) => _code.hasMatch(code);

  /// What the user typed, trimmed and in capitals, or null when it cannot be
  /// a code.
  static String? normalize(String input) {
    final code = input.trim().toUpperCase();
    return isValid(code) ? code : null;
  }
}

/// Optional server copy: blank counts as none.
String? _note(JsonReader reader, String key) {
  final value = reader.optional<String>(key);
  return value == null || value.trim().isEmpty ? null : value;
}

/// `GET /referrals`.
final class ReferralSummary {
  const ReferralSummary({
    required this.code,
    required this.joinedCount,
    this.rewardNote,
  });

  factory ReferralSummary.fromJson(Object? json) {
    final reader = JsonReader.of(json, 'referrals');
    final code = reader.required<String>('code');
    if (!ReferralCode.isValid(code)) {
      throw const FormatException('code is not a referral code');
    }
    final joined = reader.required<int>('joinedCount');
    if (joined < 0) throw const FormatException('joinedCount is negative');
    return ReferralSummary(
      code: code,
      joinedCount: joined,
      rewardNote: _note(reader, 'rewardNote'),
    );
  }

  final String code;

  /// Friends who joined with the code.
  final int joinedCount;

  /// The server's words about a reward; null while there is none.
  final String? rewardNote;
}

/// One row of the friends leaderboard. Someone with no resolved forecast has
/// no rank and no score, and comes last.
final class LeaderboardEntry {
  const LeaderboardEntry({
    required this.resolvedCount,
    required this.isYou,
    this.rank,
    this.displayName,
    this.brier,
  });

  factory LeaderboardEntry.fromJson(Object? json) {
    final reader = JsonReader.of(json, 'entry');
    final count = reader.required<int>('resolvedCount');
    if (count < 0) throw const FormatException('resolvedCount is negative');
    final rank = reader.optional<int>('rank');
    if (rank != null && rank < 1) {
      throw const FormatException('rank is below 1');
    }
    final brier = switch (reader['brier']) {
      null => null,
      final String raw => Brier.parse(raw, 'brier'),
      _ => throw const FormatException('brier has the wrong type'),
    };
    if ((rank == null) != (brier == null)) {
      throw const FormatException('rank and brier do not match');
    }
    if (count == 0 && brier != null) {
      throw const FormatException('brier has no resolved forecast');
    }
    return LeaderboardEntry(
      rank: rank,
      displayName: _note(reader, 'displayName'),
      brier: brier,
      resolvedCount: count,
      isYou: reader.required<bool>('isYou'),
    );
  }

  final int? rank;

  /// Null until the friend sets one.
  final String? displayName;
  final Brier? brier;
  final int resolvedCount;
  final bool isYou;
}

/// `GET /leaderboard/friends`: ranked entries by rank (ties share one), then
/// the unranked; at most one entry is the user.
final class Leaderboard {
  const Leaderboard(this.entries, {this.sharing = false});

  factory Leaderboard.fromJson(Object? json) {
    final reader = JsonReader.of(json, 'leaderboard');
    final sharing = reader.required<bool>('sharing');
    final entries = reader.list('entries', LeaderboardEntry.fromJson);
    if (!sharing && entries.any((entry) => !entry.isYou)) {
      throw const FormatException('private leaderboard contains friends');
    }
    if (entries.where((entry) => entry.isYou).length > 1) {
      throw const FormatException('entries has more than one isYou');
    }
    var lastRank = 0;
    var unranked = false;
    for (final entry in entries) {
      final rank = entry.rank;
      if (rank == null) {
        unranked = true;
      } else if (unranked || rank < lastRank) {
        throw const FormatException('entries are out of order');
      } else {
        lastRank = rank;
      }
    }
    return Leaderboard(entries, sharing: sharing);
  }

  final bool sharing;
  final List<LeaderboardEntry> entries;

  /// No friends are visible on this board.
  bool get isAlone => entries.every((entry) => entry.isYou);
}

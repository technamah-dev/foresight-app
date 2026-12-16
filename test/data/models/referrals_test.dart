import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/data/models/practice.dart';
import 'package:foresight/data/models/referrals.dart';

Map<String, Object?> _entry({
  Object? rank = 1,
  Object? displayName = 'Sample Friend',
  Object? brier = '0.12',
  Object? resolvedCount = 3,
  Object? isYou = false,
}) => <String, Object?>{
  'rank': rank,
  'displayName': displayName,
  'brier': brier,
  'resolvedCount': resolvedCount,
  'isYou': isYou,
};

Map<String, Object?> _unranked({bool isYou = false}) =>
    _entry(rank: null, brier: null, resolvedCount: 0, isYou: isYou);

void main() {
  group('ReferralCode', () {
    test('6 to 12 capital letters and digits', () {
      for (final code in <String>['SAMPLE', 'SAMPLE7', 'ABCDEF123456']) {
        expect(ReferralCode.isValid(code), isTrue, reason: code);
      }
      for (final code in <String>[
        'SAMPL',
        'ABCDEF1234567',
        'sample7',
        'SAMP E7',
        'SAMPLE-7',
        '',
      ]) {
        expect(ReferralCode.isValid(code), isFalse, reason: code);
      }
    });

    test('normalize trims and capitalizes what the user typed', () {
      expect(ReferralCode.normalize(' sample7 '), 'SAMPLE7');
      expect(ReferralCode.normalize('sam ple7'), isNull);
      expect(ReferralCode.normalize('abc'), isNull);
    });
  });

  group('ReferralSummary', () {
    test('reads the code, the friends who joined and a reward note', () {
      final summary = ReferralSummary.fromJson(<String, Object?>{
        'code': 'SAMPLE7',
        'joinedCount': 2,
        'rewardNote': 'A note from the server.',
      });

      expect(summary.code, 'SAMPLE7');
      expect(summary.joinedCount, 2);
      expect(summary.rewardNote, 'A note from the server.');
    });

    test('a blank or missing note is none', () {
      for (final note in <Object?>[null, '', '  ']) {
        expect(
          ReferralSummary.fromJson(<String, Object?>{
            'code': 'SAMPLE7',
            'joinedCount': 0,
            'rewardNote': note,
          }).rewardNote,
          isNull,
        );
      }
    });

    test('rejects a bad code or count', () {
      for (final json in <Map<String, Object?>>[
        <String, Object?>{'code': 'bad', 'joinedCount': 0},
        <String, Object?>{'code': 'SAMPLE7', 'joinedCount': -1},
        <String, Object?>{'code': 'SAMPLE7', 'joinedCount': '2'},
        <String, Object?>{'code': 'SAMPLE7'},
        <String, Object?>{'code': 'SAMPLE7', 'joinedCount': 0, 'rewardNote': 1},
      ]) {
        expect(() => ReferralSummary.fromJson(json), throwsFormatException);
      }
    });
  });

  group('LeaderboardEntry', () {
    test('reads a ranked friend', () {
      final entry = LeaderboardEntry.fromJson(_entry());

      expect(entry.rank, 1);
      expect(entry.displayName, 'Sample Friend');
      expect(entry.brier, Brier.parse('0.12', 'brier'));
      expect(entry.resolvedCount, 3);
      expect(entry.isYou, isFalse);
    });

    test('someone without a resolved forecast has no rank or score', () {
      final entry = LeaderboardEntry.fromJson(_unranked(isYou: true));

      expect(entry.rank, isNull);
      expect(entry.brier, isNull);
      expect(entry.isYou, isTrue);
    });

    test('a blank name is none', () {
      expect(
        LeaderboardEntry.fromJson(_entry(displayName: ' ')).displayName,
        isNull,
      );
      expect(
        LeaderboardEntry.fromJson(_entry(displayName: null)).displayName,
        isNull,
      );
    });

    test('rank and score come together, from a resolved forecast', () {
      for (final json in <Map<String, Object?>>[
        _entry(rank: 0),
        _entry(rank: null),
        _entry(brier: null),
        _entry(brier: 0.12),
        _entry(brier: '1.5'),
        _entry(resolvedCount: 0),
        _entry(resolvedCount: -1),
        _entry(isYou: null),
        _entry(displayName: 3),
      ]) {
        expect(() => LeaderboardEntry.fromJson(json), throwsFormatException);
      }
    });
  });

  group('Leaderboard', () {
    Leaderboard board(List<Map<String, Object?>> entries) =>
        Leaderboard.fromJson(<String, Object?>{
          'entries': entries,
          'sharing': true,
        });

    test('requires a sharing flag and rejects friends on a private board', () {
      for (final json in [
        {
          'entries': [_entry()],
        },
        {
          'entries': [_entry()],
          'sharing': false,
        },
      ]) {
        expect(() => Leaderboard.fromJson(json), throwsFormatException);
      }
    });

    test('ranked by rank, ties allowed, then the unranked', () {
      final read = board(<Map<String, Object?>>[
        _entry(),
        _entry(isYou: true),
        _entry(rank: 3, brier: '0.20'),
        _unranked(),
      ]);

      expect(read.entries.map((entry) => entry.rank), <int?>[1, 1, 3, null]);
      expect(read.isAlone, isFalse);
    });

    test('just the user is alone; an empty board too', () {
      expect(
        board(<Map<String, Object?>>[_unranked(isYou: true)]).isAlone,
        isTrue,
      );
      expect(board(<Map<String, Object?>>[]).isAlone, isTrue);
    });

    test('rejects disorder, two of you, or no list', () {
      for (final entries in <List<Map<String, Object?>>>[
        <Map<String, Object?>>[_entry(rank: 2), _entry()],
        <Map<String, Object?>>[_unranked(), _entry()],
        <Map<String, Object?>>[_entry(isYou: true), _unranked(isYou: true)],
      ]) {
        expect(() => board(entries), throwsFormatException);
      }
      expect(
        () => Leaderboard.fromJson(<String, Object?>{'entries': 'none'}),
        throwsFormatException,
      );
    });
  });
}

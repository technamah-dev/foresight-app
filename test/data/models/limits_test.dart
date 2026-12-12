import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/data/models/limits.dart';

void main() {
  group('Limits', () {
    test('reads the reminder and the options', () {
      final limits = Limits.fromJson(<String, Object?>{
        'sessionReminderMinutes': 30,
        'reminderOptions': <Object?>[15, 30, 60],
      });

      expect(limits.sessionReminderMinutes, 30);
      expect(limits.reminderOptions, <int>[15, 30, 60]);
      expect(() => limits.reminderOptions.add(5), throwsUnsupportedError);
    });

    test('null is off; no options is allowed', () {
      final off = Limits.fromJson(<String, Object?>{
        'sessionReminderMinutes': null,
        'reminderOptions': <Object?>[],
      });

      expect(off.sessionReminderMinutes, isNull);
      expect(off.reminderOptions, isEmpty);
    });

    test('options ascend, from 1 minute to a day', () {
      for (final options in <List<Object?>>[
        <Object?>[30, 15],
        <Object?>[15, 15],
        <Object?>[0, 15],
        <Object?>[-5],
        <Object?>[15, 1441],
        <Object?>[15.5],
        <Object?>['15'],
      ]) {
        expect(
          () => Limits.fromJson(<String, Object?>{'reminderOptions': options}),
          throwsFormatException,
          reason: '$options',
        );
      }
      expect(
        Limits.fromJson(<String, Object?>{
          'reminderOptions': <Object?>[1, Limits.maxMinutes],
        }).reminderOptions,
        <int>[1, 1440],
      );
      expect(() => Limits.fromJson(<String, Object?>{}), throwsFormatException);
    });

    test('the reminder is one of the options', () {
      expect(
        () => Limits.fromJson(<String, Object?>{
          'sessionReminderMinutes': 45,
          'reminderOptions': <Object?>[15, 30, 60],
        }),
        throwsFormatException,
      );
      expect(
        () => Limits.fromJson(<String, Object?>{
          'sessionReminderMinutes': '30',
          'reminderOptions': <Object?>[30],
        }),
        throwsFormatException,
      );
    });

    test('the PUT body sets the reminder or turns it off', () {
      expect(Limits.reminderBody(30), <String, Object?>{
        'sessionReminderMinutes': 30,
      });
      expect(Limits.reminderBody(null), <String, Object?>{
        'sessionReminderMinutes': null,
      });
    });
  });
}

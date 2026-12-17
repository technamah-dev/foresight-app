/// Limits (Sprint 5 spec §3). Phase 1 has session reminders only; the
/// options come from the server, so the app never picks the minutes.
library;

import 'package:foresight/data/models/json_reader.dart';

/// `GET /limits` and `PUT /limits`.
final class Limits {
  const Limits({required this.reminderOptions, this.sessionReminderMinutes});

  factory Limits.fromJson(Object? json) {
    final reader = JsonReader.of(json, 'limits');
    final options = switch (reader['reminderOptions']) {
      final List<Object?> list when list.every((item) => item is int) =>
        List<int>.unmodifiable(list.cast<int>()),
      _ => throw const FormatException('reminderOptions is not a list'),
    };
    var previous = 0;
    for (final minutes in options) {
      if (minutes <= previous || minutes > maxMinutes) {
        throw const FormatException('reminderOptions is out of order');
      }
      previous = minutes;
    }
    final minutes = reader.optional<int>('sessionReminderMinutes');
    if (minutes != null && !options.contains(minutes)) {
      throw const FormatException('sessionReminderMinutes is not an option');
    }
    return Limits(sessionReminderMinutes: minutes, reminderOptions: options);
  }

  /// A day: no reminder is further apart than that.
  static const int maxMinutes = 1440;

  /// The body of `PUT /limits` that sets the reminder; null turns it off.
  static Map<String, Object?> reminderBody(int? minutes) => <String, Object?>{
    'sessionReminderMinutes': minutes,
  };

  /// Null: reminders are off.
  final int? sessionReminderMinutes;

  /// Ascending, in whole minutes.
  final List<int> reminderOptions;
}

import 'package:foresight/app/startup/session_reminder_service.dart';

/// A [SessionReminderService] that records every value it is given.
class FakeSessionReminderService implements SessionReminderService {
  final List<int?> told = <int?>[];

  @override
  int? get minutes => told.isEmpty ? null : told.last;

  @override
  set minutes(int? value) => told.add(value);
}

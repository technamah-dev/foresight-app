import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/models/limits.dart';

/// Limits (Sprint 5 spec §3): session reminders in Phase 1.
abstract interface class LimitsRepository {
  Future<Result<Limits>> limits();

  /// Null turns reminders off.
  Future<Result<Limits>> setReminder(int? minutes);
}

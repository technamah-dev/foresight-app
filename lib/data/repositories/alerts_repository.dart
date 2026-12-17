import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/models/alert.dart';
import 'package:foresight/data/models/device.dart';

/// Alerts and push registration (Sprint 5 spec §3).
abstract interface class AlertsRepository {
  Future<Result<List<Alert>>> alerts();

  /// `ProRequiredFailure` for a custom alert without Pro; `RefusedFailure`
  /// when it exists already or the limit is reached.
  Future<Result<Alert>> create(NewAlert alert);

  /// An alert that is already gone counts as deleted.
  Future<Result<void>> delete(String id);

  Future<Result<void>> registerDevice({
    required String token,
    required DevicePlatform platform,
  });
}

import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/models/eligibility.dart';

abstract interface class EligibilityRepository {
  /// The server's region check. Kept for a minute; every session change
  /// clears it.
  Future<Result<Eligibility>> check();
}

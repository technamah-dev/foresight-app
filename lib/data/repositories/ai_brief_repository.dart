import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/models/ai_brief.dart';

/// The AI brief (Sprint 5 spec §3): `ProRequiredFailure` without Pro,
/// `NotFoundFailure` while there is no brief for the market.
abstract interface class AiBriefRepository {
  Future<Result<AiBrief>> brief(String ticker);
}

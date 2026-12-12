import 'package:foresight/core/errors/app_exception.dart';
import 'package:foresight/core/network/api_client.dart';
import 'package:foresight/core/network/api_endpoints.dart';
import 'package:foresight/core/utils/validators.dart';
import 'package:foresight/data/models/ai_brief.dart';

/// `GET /ai-brief/{ticker}` (Sprint 5 spec §3). The server gates it on Pro: a
/// [ProRequiredException] without it, a [NotFoundException] when there is no
/// brief yet.
final class AiBriefRemoteDataSource {
  const AiBriefRemoteDataSource(this._api);

  final ApiClient _api;

  Future<AiBrief> brief(String ticker) async {
    if (!Validators.isMarketTicker(ticker)) {
      throw const ValidationException(fields: <String>{'ticker'});
    }
    final brief = AiBrief.fromJson(
      await _api.get(ApiEndpoints.aiBrief(ticker)),
    );
    if (brief.ticker != ticker) {
      throw const FormatException('ticker does not match the request');
    }
    return brief;
  }
}

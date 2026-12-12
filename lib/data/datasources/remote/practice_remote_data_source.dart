import 'package:foresight/core/errors/app_exception.dart';
import 'package:foresight/core/network/api_client.dart';
import 'package:foresight/core/network/api_endpoints.dart';
import 'package:foresight/core/utils/idempotency.dart';
import 'package:foresight/core/utils/validators.dart';
import 'package:foresight/data/models/points.dart';
import 'package:foresight/data/models/practice.dart';

/// `/practice/*` (Sprint 4 spec §3). Throws [AppException]s and
/// [FormatException]s; the repository maps them. Answers about another market
/// or side than the request are malformed.
final class PracticeRemoteDataSource {
  const PracticeRemoteDataSource(this._api);

  final ApiClient _api;

  /// [idempotencyKey] is the order intent's UUID v4.
  Future<OrderFill> placeOrder(
    OrderRequest request, {
    required String idempotencyKey,
  }) async {
    _checkKey(idempotencyKey);
    _check(request.ticker);
    if (request.amount <= Points.zero) {
      throw const ValidationException(fields: <String>{'amount'});
    }
    final fill = OrderFill.fromJson(
      await _api.post(
        ApiEndpoints.practiceOrders,
        body: request.toJson(),
        idempotencyKey: idempotencyKey,
      ),
    );
    if (fill.ticker != request.ticker || fill.side != request.side) {
      throw const FormatException('the fill does not match the order');
    }
    return fill;
  }

  Future<Portfolio> portfolio() async =>
      Portfolio.fromJson(await _api.get(ApiEndpoints.practicePortfolio));

  /// A [NotFoundException] when the user holds no position in [ticker].
  Future<PracticePosition> position(String ticker) async {
    _check(ticker);
    final position = PracticePosition.fromJson(
      await _api.get(ApiEndpoints.practicePosition(ticker)),
    );
    if (position.ticker != ticker) {
      throw const FormatException('ticker does not match the request');
    }
    return position;
  }

  /// Sells the whole position early (S4-4).
  Future<ClosedPosition> closePosition(
    String ticker, {
    required String idempotencyKey,
  }) async {
    _checkKey(idempotencyKey);
    _check(ticker);
    final closed = ClosedPosition.fromJson(
      await _api.post(
        ApiEndpoints.closePracticePosition(ticker),
        idempotencyKey: idempotencyKey,
      ),
    );
    if (closed.ticker != ticker) {
      throw const FormatException('ticker does not match the request');
    }
    return closed;
  }

  /// [cursor] is the previous page's cursor.
  Future<ActivityPage> activity({String? cursor}) async =>
      ActivityPage.fromJson(
        await _api.get(
          ApiEndpoints.practiceActivity,
          query: <String, Object?>{'cursor': cursor},
        ),
      );

  /// No ticker outside the server's pattern ever reaches a request path.
  static void _check(String ticker) {
    if (!Validators.isMarketTicker(ticker)) throw const NotFoundException();
  }

  /// A malformed key is a bug in the caller, not a server answer.
  static void _checkKey(String key) {
    if (!IdempotencyKeys.isValid(key)) {
      throw ArgumentError.value(
        '<redacted>',
        'idempotencyKey',
        'not a UUID v4',
      );
    }
  }
}

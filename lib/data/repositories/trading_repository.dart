import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/models/practice.dart';

/// Trading, behind one seam (build prompt §6): practice points in Phase 1
/// (`PracticeTradingRepository`), Kalshi's TSV path in Phase 2
/// (`KalshiTsvTradingRepository`, a stub). The server decides every fill,
/// balance and settlement; nothing here is cached, so every answer is fresh.
abstract interface class TradingRepository {
  /// Places [request]. [idempotencyKey] is the intent's UUID v4: a retry of
  /// the same intent passes the same key and gets the same fill.
  Future<Result<OrderFill>> placeOrder(
    OrderRequest request, {
    required String idempotencyKey,
  });

  Future<Result<Portfolio>> portfolio();

  /// `Ok(null)` when the user holds no position in [ticker].
  Future<Result<PracticePosition?>> position(String ticker);

  /// Sells the whole position in [ticker] early. [idempotencyKey] as in
  /// [placeOrder].
  Future<Result<ClosedPosition>> closePosition(
    String ticker, {
    required String idempotencyKey,
  });

  /// One page of the history, newest first; [cursor] is the previous page's.
  Future<Result<ActivityPage>> activity({String? cursor});
}

import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/models/practice.dart';
import 'package:foresight/data/repositories/trading_repository.dart';

/// Phase 2 seam: real-money trading through Kalshi's TSV agreement. A stub:
/// every call fails, nothing is sent. Never registered in Phase 1; any Phase 2
/// path must also pass the `realMoneyTrading` flag and `RealMoneyGuard`.
// TODO(owner): Kalshi TSV integration details (open question 10), Sprint 6.
final class KalshiTsvTradingRepository implements TradingRepository {
  const KalshiTsvTradingRepository();

  @override
  Future<Result<OrderFill>> placeOrder(
    OrderRequest request, {
    required String idempotencyKey,
  }) async => const Err<OrderFill>(UnknownFailure());

  @override
  Future<Result<Portfolio>> portfolio() async =>
      const Err<Portfolio>(UnknownFailure());

  @override
  Future<Result<PracticePosition?>> position(String ticker) async =>
      const Err<PracticePosition?>(UnknownFailure());

  @override
  Future<Result<ClosedPosition>> closePosition(
    String ticker, {
    required String idempotencyKey,
  }) async => const Err<ClosedPosition>(UnknownFailure());

  @override
  Future<Result<ActivityPage>> activity({String? cursor}) async =>
      const Err<ActivityPage>(UnknownFailure());
}

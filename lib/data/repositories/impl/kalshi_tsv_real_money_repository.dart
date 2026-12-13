import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/models/real_money.dart';
import 'package:foresight/data/repositories/real_money_repository.dart';

/// Phase 2 stub: every call fails and nothing is sent. Only the Phase 2
/// routes' bindings build it, and those routes need the `realMoneyTrading`
/// flag, `RealMoneyGuard` and the server's eligibility; Phase 1's data layer
/// never registers it.
// TODO(owner): Kalshi TSV integration details (Sprint 6 spec S6-1, S6-2).
final class KalshiTsvRealMoneyRepository implements RealMoneyRepository {
  const KalshiTsvRealMoneyRepository();

  @override
  Future<Result<void>> startVerification() async =>
      const Err<void>(UnknownFailure());

  @override
  Future<Result<void>> startDeposit() async =>
      const Err<void>(UnknownFailure());

  @override
  Future<Result<void>> startWithdrawal() async =>
      const Err<void>(UnknownFailure());

  @override
  Future<Result<void>> placeOrder(
    RealMoneyOrder order, {
    required String idempotencyKey,
  }) async => const Err<void>(UnknownFailure());
}

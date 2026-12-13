import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/models/real_money.dart';

/// Phase 2 seam: the user's real-money account and orders at Kalshi, under
/// the TSV agreement. Its shape is a placeholder until Kalshi says how a TSV
/// acts for its users (Sprint 6 spec S6-1 and S6-2); the calls may become
/// links to Kalshi's own flows. Never throws.
abstract interface class RealMoneyRepository {
  /// Starts the identity check (KYC) for the user's Kalshi membership.
  Future<Result<void>> startVerification();

  /// Starts adding funds to the user's Kalshi account.
  Future<Result<void>> startDeposit();

  /// Starts a withdrawal from the user's Kalshi account.
  Future<Result<void>> startWithdrawal();

  /// Places [order]; the same [idempotencyKey] never places it twice.
  Future<Result<void>> placeOrder(
    RealMoneyOrder order, {
    required String idempotencyKey,
  });
}

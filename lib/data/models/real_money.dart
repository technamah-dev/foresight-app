import 'package:foresight/core/utils/validators.dart';
import 'package:foresight/data/models/market.dart';

/// A real-money order, as far as it is known before Kalshi's TSV details
/// (Sprint 6 spec S6-2): the market, the side and a number of contracts. No
/// price, amount or fee: those wait for Kalshi's order model.
final class RealMoneyOrder {
  const RealMoneyOrder({
    required this.ticker,
    required this.side,
    required this.contracts,
  });

  static const minContracts = 1;

  /// Bounds the input to four digits. It is not a trading limit: the most a
  /// trade may be is a Phase 2 limit (S6-3).
  static const maxContracts = 9999;

  final String ticker;
  final MarketSide side;
  final int contracts;

  /// A market ticker and a number of contracts within the bounds.
  bool get isValid =>
      Validators.isMarketTicker(ticker) &&
      contracts >= minContracts &&
      contracts <= maxContracts;
}

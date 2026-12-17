import 'dart:async';

import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/models/real_money.dart';
import 'package:foresight/data/repositories/real_money_repository.dart';

/// Records every Phase 2 call and answers [result], failing like the Kalshi
/// stub unless a test says otherwise. While [hold] is set, calls wait for it.
class FakeRealMoneyRepository implements RealMoneyRepository {
  final List<String> calls = <String>[];
  final List<({RealMoneyOrder order, String idempotencyKey})> orders =
      <({RealMoneyOrder order, String idempotencyKey})>[];
  Result<void> result = const Err<void>(
    UnknownFailure(messageKey: 'real_money.not_available'),
  );
  Completer<void>? hold;

  Future<Result<void>> _answer(String call) async {
    calls.add(call);
    await hold?.future;
    return result;
  }

  @override
  Future<Result<void>> startVerification() => _answer('startVerification');

  @override
  Future<Result<void>> startDeposit() => _answer('startDeposit');

  @override
  Future<Result<void>> startWithdrawal() => _answer('startWithdrawal');

  @override
  Future<Result<void>> placeOrder(
    RealMoneyOrder order, {
    required String idempotencyKey,
  }) {
    orders.add((order: order, idempotencyKey: idempotencyKey));
    return _answer('placeOrder');
  }
}

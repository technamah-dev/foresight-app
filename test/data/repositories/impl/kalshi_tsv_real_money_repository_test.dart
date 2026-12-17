import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/real_money.dart';
import 'package:foresight/data/repositories/impl/kalshi_tsv_real_money_repository.dart';
import 'package:foresight/data/repositories/real_money_repository.dart';

void main() {
  test('the Phase 2 stub fails every call and sends nothing, so the screen '
      "says real-money trading isn't available yet", () async {
    const RealMoneyRepository stub = KalshiTsvRealMoneyRepository();

    final results = <Result<void>>[
      await stub.startVerification(),
      await stub.startDeposit(),
      await stub.startWithdrawal(),
      await stub.placeOrder(
        const RealMoneyOrder(
          ticker: 'SAMPLE-BTC-27JAN-100K',
          side: MarketSide.yes,
          contracts: 1,
        ),
        idempotencyKey: 'sample-key',
      ),
    ];

    for (final result in results) {
      expect(
        result,
        isA<Err<void>>().having(
          (e) => e.failure,
          'failure',
          isA<UnknownFailure>().having(
            (f) => f.messageKey,
            'messageKey',
            'real_money.not_available',
          ),
        ),
      );
    }
  });
}

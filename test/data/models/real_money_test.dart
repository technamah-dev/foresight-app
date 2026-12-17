import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/real_money.dart';

const _ticker = 'SAMPLE-BTC-27JAN-100K';

RealMoneyOrder _order({String ticker = _ticker, int contracts = 1}) =>
    RealMoneyOrder(ticker: ticker, side: MarketSide.yes, contracts: contracts);

void main() {
  test('a market ticker and 1 to 9,999 contracts is valid', () {
    expect(_order().isValid, isTrue);
    expect(_order(contracts: RealMoneyOrder.maxContracts).isValid, isTrue);
  });

  test('no contracts, too many, or not a market ticker is not', () {
    expect(_order(contracts: 0).isValid, isFalse);
    expect(_order(contracts: -1).isValid, isFalse);
    expect(_order(contracts: 10000).isValid, isFalse);
    expect(_order(ticker: '../markets').isValid, isFalse);
    expect(_order(ticker: '').isValid, isFalse);
  });

  test('it carries the market, the side and the contracts only', () {
    const order = RealMoneyOrder(
      ticker: _ticker,
      side: MarketSide.no,
      contracts: 3,
    );

    expect(order.ticker, _ticker);
    expect(order.side, MarketSide.no);
    expect(order.contracts, 3);
  });
}

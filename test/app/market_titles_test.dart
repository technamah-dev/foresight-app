import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/market_titles.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/models/market.dart';

import '../helpers/fake_market_repository.dart';
import '../modules/market_detail/market_detail_view_model_test.dart'
    show detail, ticker;

void main() {
  late FakeMarketRepository markets;

  setUp(() {
    markets = FakeMarketRepository()
      ..onDetail = ((_) => Ok<MarketDetail>(detail()));
  });

  test('the ticker until the title arrives, each read once', () async {
    final titles = MarketTitles(markets)..load(<String>[ticker, ticker]);
    expect(titles.of(ticker), ticker);
    await pumpEventQueue();

    expect(titles.of(ticker), detail().market.title);
    titles.load(<String>[ticker]);
    expect(markets.detailCalls, <(String, bool)>[(ticker, false)]);
  });

  test('a failed read keeps the ticker and is tried again', () async {
    markets.onDetail = (_) => const Err<MarketDetail>(NetworkFailure());
    final titles = MarketTitles(markets)..load(<String>[ticker]);
    await pumpEventQueue();
    expect(titles.of(ticker), ticker);

    markets.onDetail = (_) => Ok<MarketDetail>(detail());
    titles.load(<String>[ticker]);
    await pumpEventQueue();
    expect(titles.of(ticker), detail().market.title);
    expect(markets.detailCalls, hasLength(2));
  });

  test('answers after close are dropped', () async {
    markets.holdDetail = true;
    final titles = MarketTitles(markets)..load(<String>[ticker]);
    await pumpEventQueue();
    titles.close();
    markets.heldDetails.single.complete(Ok<MarketDetail>(detail()));
    await pumpEventQueue();

    expect(titles.of(ticker), ticker);
  });
}

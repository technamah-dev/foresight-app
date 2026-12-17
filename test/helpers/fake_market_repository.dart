import 'dart:async';

import 'package:foresight/core/config/feature_flags.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/models/app_config.dart';
import 'package:foresight/data/models/candle.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/market_page.dart';
import 'package:foresight/data/models/market_query.dart';
import 'package:foresight/data/models/orderbook.dart';
import 'package:foresight/data/repositories/config_repository.dart';
import 'package:foresight/data/repositories/market_repository.dart';

typedef ListCall = ({MarketQuery query, String? cursor, bool refresh});

/// A [MarketRepository] for view model tests. List calls are recorded and
/// answered by [onList]; with [hold] on they wait in [held] until a test
/// completes them, to check what happens to late answers.
class FakeMarketRepository implements MarketRepository {
  FakeMarketRepository({Result<MarketPage> Function(ListCall call)? onList})
    : onList = onList ?? ((_) => const Ok<MarketPage>(MarketPage(markets: [])));

  Result<MarketPage> Function(ListCall call) onList;
  final List<ListCall> listCalls = <ListCall>[];

  bool hold = false;
  final List<(ListCall, Completer<Result<MarketPage>>)> held =
      <(ListCall, Completer<Result<MarketPage>>)>[];

  Result<MarketDetail> Function(String ticker)? onDetail;
  final List<(String, bool)> detailCalls = <(String, bool)>[];

  /// With [holdDetail] on, detail calls wait in [heldDetails].
  bool holdDetail = false;
  final List<Completer<Result<MarketDetail>>> heldDetails =
      <Completer<Result<MarketDetail>>>[];

  Result<CandleSeries> Function(String ticker, CandleRange range)? onCandles;
  final List<(String, CandleRange, bool)> candleCalls =
      <(String, CandleRange, bool)>[];

  bool holdCandles = false;
  final List<(CandleRange, Completer<Result<CandleSeries>>)> heldCandles =
      <(CandleRange, Completer<Result<CandleSeries>>)>[];

  @override
  Future<Result<MarketPage>> list(
    MarketQuery query, {
    String? cursor,
    bool refresh = false,
  }) {
    final call = (query: query, cursor: cursor, refresh: refresh);
    listCalls.add(call);
    if (hold) {
      final answer = Completer<Result<MarketPage>>();
      held.add((call, answer));
      return answer.future;
    }
    return Future<Result<MarketPage>>.value(onList(call));
  }

  /// Answers the oldest held call with [onList].
  void release() {
    final (call, answer) = held.removeAt(0);
    answer.complete(onList(call));
  }

  @override
  Future<Result<MarketDetail>> detail(String ticker, {bool refresh = false}) {
    detailCalls.add((ticker, refresh));
    if (holdDetail) {
      final answer = Completer<Result<MarketDetail>>();
      heldDetails.add(answer);
      return answer.future;
    }
    return Future<Result<MarketDetail>>.value(
      onDetail?.call(ticker) ?? const Err<MarketDetail>(NotFoundFailure()),
    );
  }

  Result<Orderbook> Function(String ticker)? onOrderbook;
  final List<String> orderbookCalls = <String>[];

  /// With [holdOrderbook] on, orderbook calls wait in [heldOrderbooks].
  bool holdOrderbook = false;
  final List<Completer<Result<Orderbook>>> heldOrderbooks =
      <Completer<Result<Orderbook>>>[];

  @override
  Future<Result<Orderbook>> orderbook(String ticker) {
    orderbookCalls.add(ticker);
    if (holdOrderbook) {
      final answer = Completer<Result<Orderbook>>();
      heldOrderbooks.add(answer);
      return answer.future;
    }
    return Future<Result<Orderbook>>.value(
      onOrderbook?.call(ticker) ?? const Err<Orderbook>(NotFoundFailure()),
    );
  }

  @override
  Future<Result<CandleSeries>> candles(
    String ticker,
    CandleRange range, {
    bool refresh = false,
  }) {
    candleCalls.add((ticker, range, refresh));
    if (holdCandles) {
      final answer = Completer<Result<CandleSeries>>();
      heldCandles.add((range, answer));
      return answer.future;
    }
    return Future<Result<CandleSeries>>.value(
      onCandles?.call(ticker, range) ??
          const Err<CandleSeries>(NotFoundFailure()),
    );
  }
}

/// A [ConfigRepository] that answers a sample config, or [failure], and
/// counts its loads.
class FakeConfigRepository implements ConfigRepository {
  FakeConfigRepository({
    this.attributionText,
    this.marketSort = false,
    this.failure,
    this.proProductIds = const <String>[],
    this.subscriptionTerms,
  });

  final String? attributionText;
  final bool marketSort;
  AppFailure? failure;
  List<String> proProductIds;
  String? subscriptionTerms;
  int loads = 0;

  /// Set by the test to mirror what the real repository does: loading the
  /// config applies its flags.
  FeatureFlagService? flags;

  @override
  Future<Result<AppConfig>> load({bool refresh = false}) async {
    loads++;
    final failure = this.failure;
    if (failure != null) return Err<AppConfig>(failure);
    final config = AppConfig(
      featureFlags: FeatureFlags(marketSort: marketSort),
      disclosures: LegalDisclosures(
        version: 'v1',
        howContractsWork: 'Sample text',
        riskDisclosure: 'Sample text',
        subscriptionTerms: subscriptionTerms,
      ),
      attributionText: attributionText,
      proProductIds: proProductIds,
    );
    flags?.remote = config.featureFlags;
    return Ok<AppConfig>(config);
  }
}

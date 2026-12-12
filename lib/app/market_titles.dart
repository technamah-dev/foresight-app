import 'dart:async';

import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/repositories/market_repository.dart';
import 'package:get/get.dart';

/// Market titles for screens that only have tickers, such as the portfolio
/// and the activity list. Each ticker's title is read once, through the
/// market cache, and shows as it arrives; the ticker shows until then. A
/// failed read is tried again on the next [load].
class MarketTitles {
  MarketTitles(this._markets);

  final MarketRepository _markets;
  final RxMap<String, String> _titles = <String, String>{}.obs;
  final Set<String> _asked = <String>{};
  bool _closed = false;

  /// [ticker]'s title, or the ticker until it is known. Read inside `Obx`,
  /// it rebuilds when the title arrives.
  String of(String ticker) => _titles[ticker] ?? ticker;

  /// Reads the titles not yet known or asked for.
  void load(Iterable<String> tickers) {
    for (final ticker in tickers) {
      if (_asked.add(ticker)) unawaited(_load(ticker));
    }
  }

  Future<void> _load(String ticker) async {
    final result = await _markets.detail(ticker);
    if (_closed) return;
    switch (result) {
      case Ok(:final value):
        _titles[ticker] = value.market.title;
      case Err():
        _asked.remove(ticker);
    }
  }

  /// Drops answers still on their way; call from the view model's onClose.
  void close() => _closed = true;
}

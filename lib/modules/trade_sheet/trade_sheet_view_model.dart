import 'dart:async';

import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/core/errors/app_exception.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/services/analytics_service.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/core/utils/foreground_timer.dart';
import 'package:foresight/core/utils/idempotency.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/points.dart';
import 'package:foresight/data/models/practice.dart';
import 'package:foresight/data/models/price.dart';
import 'package:foresight/data/repositories/market_repository.dart';
import 'package:foresight/data/repositories/trading_repository.dart';
import 'package:get/get.dart';

/// Why Confirm is off, for the line under the amount. Null when it is on, or
/// while there is nothing to say yet.
enum TradeBlock {
  marketClosed('trade_sheet.market_closed'),
  noPrice('trade_sheet.no_price'),
  tooSmall('trade_sheet.amount_too_small'),
  overBalance('trade_sheet.amount_over_balance');

  TradeBlock(this.messageKey);

  final String messageKey;
}

/// The practice trade sheet (Sprint 4 spec §4): pick a side and an amount of
/// points, see what it buys at the current ask, confirm. The server decides
/// the fill; the sheet only estimates it.
class TradeSheetViewModel extends GetxController {
  /// `ticker` is null when the route's ticker is not a market ticker: the
  /// sheet then says the market was not found, and sends nothing.
  TradeSheetViewModel({
    required this._ticker,
    required MarketSide side,
    required this._markets,
    required this._trading,
    required this._navigation,
    required this._analytics,
    this._keys = const IdempotencyKeys(),
    this._refreshInterval = defaultRefreshInterval,
  }) : side = side.obs;

  /// How often the ask is read again while the sheet is open.
  static const Duration defaultRefreshInterval = Duration(seconds: 15);

  /// Spec S4-2: the quick amounts, in whole points.
  static const List<int> quickAmounts = <int>[10, 50, 100, 500];

  /// At most nine digits: far above any practice balance.
  static const int maxAmountDigits = 9;

  final String? _ticker;
  final MarketRepository _markets;
  final TradingRepository _trading;
  final NavigationService _navigation;
  final AnalyticsService _analytics;
  final IdempotencyKeys _keys;
  final Duration _refreshInterval;

  final Rx<ViewState<MarketDetail>> market = Rx<ViewState<MarketDetail>>(
    const ViewLoading<MarketDetail>(),
  );
  final Rx<MarketSide> side;

  /// The amount as typed: digits only, no leading zeros; empty for none.
  final RxString amountText = ''.obs;

  final Rxn<Points> balance = Rxn<Points>();
  final Rxn<Price> yesAsk = Rxn<Price>();
  final Rxn<Price> noAsk = Rxn<Price>();

  /// The orderbook has been read at least once.
  final RxBool askLoaded = false.obs;

  /// The last orderbook read failed: the ask on screen may be out of date.
  final RxBool askStale = false.obs;

  final RxBool submitting = false.obs;

  /// The last confirm failed; shown until the next change or confirm.
  final Rxn<AppFailure> orderError = Rxn<AppFailure>();

  /// The current intent's key. A retry after a failure that may not have
  /// reached the server reuses it; a new amount or side, a success or a
  /// definite refusal starts a new intent.
  String? _intentKey;

  ForegroundTimer? _timer;
  bool _paused = false;
  int _marketGeneration = 0;
  int _bookGeneration = 0;
  int _balanceGeneration = 0;
  bool _closed = false;
  bool _opened = false;

  Price? get ask => switch (side.value) {
    MarketSide.yes => yesAsk.value,
    MarketSide.no => noAsk.value,
  };

  /// The amount in whole points, or null when none is typed.
  Points? get amount {
    final text = amountText.value;
    return text.isEmpty ? null : Points.whole(int.parse(text));
  }

  /// What the amount buys at the current ask; null without both.
  OrderEstimate? get estimate {
    final amount = this.amount;
    final ask = this.ask;
    if (amount == null || ask == null) return null;
    return OrderEstimate.of(amount, ask);
  }

  bool get _marketOpen => switch (market.value) {
    ViewData<MarketDetail>(:final data) => data.market.isOpen,
    _ => false,
  };

  /// Why Confirm is off, or null.
  TradeBlock? get block {
    if (market.value is! ViewData<MarketDetail>) return null;
    if (!_marketOpen) return TradeBlock.marketClosed;
    if (askLoaded.value && ask == null) return TradeBlock.noPrice;
    final amount = this.amount;
    if (amount == null) return null;
    final estimate = this.estimate;
    if (estimate != null && estimate.contracts < 1) return TradeBlock.tooSmall;
    final balance = this.balance.value;
    if (balance != null && amount > balance) return TradeBlock.overBalance;
    return null;
  }

  bool get canConfirm =>
      !submitting.value &&
      _marketOpen &&
      balance.value != null &&
      (estimate?.contracts ?? 0) >= 1 &&
      block == null;

  @override
  void onReady() {
    super.onReady();
    // GetX runs onReady after a frame; the sheet may be gone by then.
    if (_closed) return;
    final ticker = _ticker;
    if (ticker == null) {
      market.value = const ViewFailure<MarketDetail>(NotFoundFailure());
      return;
    }
    unawaited(load());
    unawaited(_loadBalance());
    unawaited(_loadBook());
    _timer = ForegroundTimer(_refreshInterval, () => unawaited(_loadBook()));
    if (_paused) _timer?.pause();
  }

  /// The market's title and status. A failure with nothing on screen shows
  /// the error; Retry calls this again. [refresh] skips the cache.
  Future<void> load({bool refresh = false}) async {
    final ticker = _ticker;
    if (ticker == null) return;
    final generation = ++_marketGeneration;
    if (market.value is! ViewData<MarketDetail>) {
      market.value = const ViewLoading<MarketDetail>();
    }
    final result = await _markets.detail(ticker, refresh: refresh);
    if (_closed || generation != _marketGeneration) return;
    switch (result) {
      case Ok(:final value):
        market.value = ViewData<MarketDetail>(value);
        if (!_opened) {
          _opened = true;
          _analytics.track(
            TradeSheetOpened(ticker: ticker, side: side.value.apiValue),
          );
        }
      case Err(:final failure):
        if (market.value is! ViewData<MarketDetail>) {
          market.value = ViewFailure<MarketDetail>(failure);
        }
    }
  }

  Future<void> _loadBook() async {
    final ticker = _ticker;
    if (ticker == null) return;
    final generation = ++_bookGeneration;
    final result = await _markets.orderbook(ticker);
    if (_closed || generation != _bookGeneration) return;
    switch (result) {
      case Ok(:final value):
        yesAsk.value = value.impliedYesAsk;
        noAsk.value = value.impliedNoAsk;
        askLoaded.value = true;
        askStale.value = false;
      case Err():
        askStale.value = true;
    }
  }

  Future<void> _loadBalance() async {
    final generation = ++_balanceGeneration;
    final result = await _trading.portfolio();
    if (_closed || generation != _balanceGeneration) return;
    if (result case Ok(:final value)) balance.value = value.balance;
  }

  /// Reads the ask again now, e.g. from the stale banner.
  Future<void> refreshAsk() => _loadBook();

  void selectSide(MarketSide value) {
    if (submitting.value || value == side.value) return;
    side.value = value;
    _newIntent();
  }

  /// Keeps digits only, without leading zeros, at most [maxAmountDigits].
  void setAmountText(String raw) {
    if (submitting.value) return;
    var digits = raw.replaceAll(RegExp(r'\D'), '');
    digits = digits.replaceFirst(RegExp('^0+'), '');
    if (digits.length > maxAmountDigits) {
      digits = digits.substring(0, maxAmountDigits);
    }
    if (digits == amountText.value) return;
    amountText.value = digits;
    _newIntent();
  }

  void pickQuickAmount(int points) => setAmountText('$points');

  void _newIntent() {
    _intentKey = null;
    orderError.value = null;
  }

  /// Sends the order. Success replaces the sheet with the order result.
  Future<void> confirm() async {
    final ticker = _ticker;
    final amount = this.amount;
    if (ticker == null || amount == null || !canConfirm) return;
    final key = _intentKey ??= _keys.next();
    final request = OrderRequest(
      ticker: ticker,
      side: side.value,
      amount: amount,
    );
    submitting.value = true;
    orderError.value = null;
    final result = await _trading.placeOrder(request, idempotencyKey: key);
    if (_closed) return;
    submitting.value = false;
    switch (result) {
      case Ok(:final value):
        _intentKey = null;
        _analytics.track(
          PracticeOrderPlaced(ticker: ticker, side: request.side.apiValue),
        );
        unawaited(_navigation.offNamed(Routes.orderResult, arguments: value));
      case Err(:final failure):
        orderError.value = failure;
        // The server answered this intent for good: a retry is a new one.
        if (failure is TradeRejectedFailure || failure is ValidationFailure) {
          _intentKey = null;
        }
        if (failure is TradeRejectedFailure) {
          switch (failure.reason) {
            case TradeRejection.insufficientBalance:
              unawaited(_loadBalance());
            case TradeRejection.noLiquidity:
              unawaited(_loadBook());
            case TradeRejection.marketClosed:
              unawaited(load(refresh: true));
          }
        }
    }
  }

  /// From the not-found state: back to Markets when it is open below, else
  /// Markets alone.
  void openMarkets() {
    if (!_navigation.backTo(Routes.markets)) {
      unawaited(_navigation.offAllNamed(Routes.markets));
    }
  }

  /// Another page covers this screen: the refresh timer pauses (Sprint 19
  /// spec U3).
  void pauseUpdates() {
    _paused = true;
    _timer?.pause();
  }

  /// The screen shows again: the timer resumes, with one refresh if a full
  /// interval passed.
  void resumeUpdates() {
    _paused = false;
    _timer?.resume();
  }

  @override
  void onClose() {
    _closed = true;
    _timer?.cancel();
    super.onClose();
  }
}

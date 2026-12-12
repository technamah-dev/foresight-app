import 'package:foresight/core/utils/validators.dart';
import 'package:foresight/data/models/json_reader.dart';
import 'package:foresight/data/models/market_tick.dart';
import 'package:foresight/data/models/price.dart';

/// Where a market is in its life. A value the app does not know reads as
/// [unknown], so a new server value never breaks parsing.
enum MarketStatus {
  upcoming,
  open,
  closed,
  settled,
  unknown;

  static MarketStatus parse(String raw) =>
      values.firstWhere((status) => status.name == raw, orElse: () => unknown);
}

/// The two sides of a market's contract.
enum MarketSide {
  yes,
  no;

  /// The API value: "yes" or "no".
  String get apiValue => name;

  /// A required JSON field: anything but "yes" or "no" is a
  /// [FormatException] that names [field], never the value.
  static MarketSide fromJson(Object? json, String field) => switch (json) {
    'yes' => yes,
    'no' => no,
    _ => throw FormatException('$field is not a side'),
  };
}

/// The Phase 1 categories (no sports). The server may send others; they show
/// without a category label.
enum MarketCategory {
  economy,
  crypto,
  culture,
  weather;

  /// The value for `GET /markets?category=`.
  String get apiValue => name;

  static MarketCategory? tryParse(String raw) {
    for (final category in values) {
      if (category.name == raw) return category;
    }
    return null;
  }
}

/// Who settles a market, e.g. a statistics agency.
final class SettlementSource {
  const SettlementSource({required this.name, this.url});

  factory SettlementSource.fromJson(Object? json) {
    final reader = JsonReader.of(json, 'settlementSource');
    return SettlementSource(
      name: reader.required<String>('name'),
      url: _httpsUrl(reader.optional<String>('url')),
    );
  }

  final String name;

  /// Kept only when it is an absolute https URL, so the app never opens an
  /// unexpected scheme.
  final Uri? url;

  static Uri? _httpsUrl(String? raw) {
    final uri = raw == null ? null : Uri.tryParse(raw);
    return uri != null && uri.isScheme('https') && uri.host.isNotEmpty
        ? uri
        : null;
  }
}

/// A market as the list shows it: `MarketSummary` in the BFF
/// (`src/markets/mapper.ts`). Every field the BFF may leave null is nullable.
final class MarketSummary {
  const MarketSummary({
    required this.ticker,
    required this.eventTicker,
    required this.seriesTicker,
    required this.title,
    required this.category,
    required this.status,
    this.eventTitle,
    this.yesSubTitle,
    this.noSubTitle,
    this.openTime,
    this.closeTime,
    this.expectedExpirationTime,
    this.yesBid,
    this.yesAsk,
    this.noBid,
    this.noAsk,
    this.lastPrice,
    this.previousPrice,
    this.volume,
    this.volume24h,
    this.openInterest,
    this.result,
  });

  factory MarketSummary.fromJson(Object? json) {
    final reader = JsonReader.of(json, 'market');
    final ticker = reader.required<String>('ticker');
    if (!Validators.isMarketTicker(ticker)) {
      throw const FormatException('ticker is not a market ticker');
    }
    return MarketSummary(
      ticker: ticker,
      eventTicker: reader.required<String>('eventTicker'),
      seriesTicker: reader.required<String>('seriesTicker'),
      title: reader.required<String>('title'),
      eventTitle: reader.optional<String>('eventTitle'),
      yesSubTitle: reader.optional<String>('yesSubTitle'),
      noSubTitle: reader.optional<String>('noSubTitle'),
      category: reader.required<String>('category'),
      status: MarketStatus.parse(reader.required<String>('status')),
      openTime: reader.optionalTimestamp('openTime'),
      closeTime: reader.optionalTimestamp('closeTime'),
      expectedExpirationTime: reader.optionalTimestamp(
        'expectedExpirationTime',
      ),
      yesBid: Price.fromJson(reader['yesBid'], 'yesBid'),
      yesAsk: Price.fromJson(reader['yesAsk'], 'yesAsk'),
      noBid: Price.fromJson(reader['noBid'], 'noBid'),
      noAsk: Price.fromJson(reader['noAsk'], 'noAsk'),
      lastPrice: Price.fromJson(reader['lastPrice'], 'lastPrice'),
      previousPrice: Price.fromJson(reader['previousPrice'], 'previousPrice'),
      volume: Quantity.fromJson(reader['volume'], 'volume'),
      volume24h: Quantity.fromJson(reader['volume24h'], 'volume24h'),
      openInterest: Quantity.fromJson(reader['openInterest'], 'openInterest'),
      result: reader.optional<String>('result'),
    );
  }

  final String ticker;
  final String eventTicker;
  final String seriesTicker;
  final String title;
  final String? eventTitle;
  final String? yesSubTitle;
  final String? noSubTitle;

  /// As the server sends it; see [knownCategory].
  final String category;
  final MarketStatus status;
  final DateTime? openTime;
  final DateTime? closeTime;
  final DateTime? expectedExpirationTime;
  final Price? yesBid;
  final Price? yesAsk;
  final Price? noBid;
  final Price? noAsk;
  final Price? lastPrice;

  /// The last price a day ago.
  final Price? previousPrice;
  final Quantity? volume;
  final Quantity? volume24h;
  final Quantity? openInterest;

  /// Set once the market settles.
  final String? result;

  MarketCategory? get knownCategory => MarketCategory.tryParse(category);

  bool get isOpen => status == MarketStatus.open;

  /// The market's chance of Yes: the last trade, or halfway between the Yes
  /// bid and ask before any trade. Null when neither is known.
  Price? get chance {
    final last = lastPrice;
    if (last != null) return last;
    final bid = yesBid;
    final ask = yesAsk;
    return bid != null && ask != null ? Price.midpoint(bid, ask) : null;
  }

  /// [chance] minus [previousPrice], in ten-thousandths. Null when either is
  /// unknown.
  int? get chanceChange {
    final now = chance;
    final before = previousPrice;
    return now == null || before == null
        ? null
        : now.tenThousandths - before.tenThousandths;
  }

  /// This market after a live update. The No side mirrors the Yes side: the
  /// No bid is 1 − the Yes ask, and the No ask is 1 − the Yes bid.
  MarketSummary applyTick(MarketTick tick) => MarketSummary(
    ticker: ticker,
    eventTicker: eventTicker,
    seriesTicker: seriesTicker,
    title: title,
    eventTitle: eventTitle,
    yesSubTitle: yesSubTitle,
    noSubTitle: noSubTitle,
    category: category,
    status: status,
    openTime: openTime,
    closeTime: closeTime,
    expectedExpirationTime: expectedExpirationTime,
    yesBid: tick.yesBid ?? yesBid,
    yesAsk: tick.yesAsk ?? yesAsk,
    noBid: tick.yesAsk?.complement ?? noBid,
    noAsk: tick.yesBid?.complement ?? noAsk,
    lastPrice: tick.lastPrice ?? lastPrice,
    previousPrice: previousPrice,
    volume: tick.volume ?? volume,
    volume24h: volume24h,
    openInterest: tick.openInterest ?? openInterest,
    result: result,
  );
}

/// One market with its rules: `MarketDetail` in the BFF, which is the
/// summary's fields plus these, in one flat object.
final class MarketDetail {
  const MarketDetail({
    required this.market,
    this.eventSubtitle,
    this.rulesPrimary,
    this.rulesSecondary,
    this.settlementSources = const <SettlementSource>[],
    this.canCloseEarly,
    this.latestExpirationTime,
  });

  factory MarketDetail.fromJson(Object? json) {
    final reader = JsonReader.of(json, 'market');
    return MarketDetail(
      market: MarketSummary.fromJson(json),
      eventSubtitle: reader.optional<String>('eventSubtitle'),
      rulesPrimary: reader.optional<String>('rulesPrimary'),
      rulesSecondary: reader.optional<String>('rulesSecondary'),
      settlementSources: switch (reader['settlementSources']) {
        null => const <SettlementSource>[],
        final List<Object?> list => List<SettlementSource>.unmodifiable(
          list.map(SettlementSource.fromJson),
        ),
        _ => throw const FormatException('settlementSources is not a list'),
      },
      canCloseEarly: reader.optional<bool>('canCloseEarly'),
      latestExpirationTime: reader.optionalTimestamp('latestExpirationTime'),
    );
  }

  final MarketSummary market;
  final String? eventSubtitle;
  final String? rulesPrimary;
  final String? rulesSecondary;
  final List<SettlementSource> settlementSources;
  final bool? canCloseEarly;
  final DateTime? latestExpirationTime;

  MarketDetail applyTick(MarketTick tick) => MarketDetail(
    market: market.applyTick(tick),
    eventSubtitle: eventSubtitle,
    rulesPrimary: rulesPrimary,
    rulesSecondary: rulesSecondary,
    settlementSources: settlementSources,
    canCloseEarly: canCloseEarly,
    latestExpirationTime: latestExpirationTime,
  );
}

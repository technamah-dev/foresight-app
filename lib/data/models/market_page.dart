import 'package:foresight/data/models/json_reader.dart';
import 'package:foresight/data/models/market.dart';

/// One page of `GET /markets`.
final class MarketPage {
  const MarketPage({required this.markets, this.nextCursor});

  factory MarketPage.fromJson(Object? json) {
    final reader = JsonReader.of(json, 'market page');
    final cursor = reader.optional<String>('nextCursor');
    return MarketPage(
      markets: switch (reader['markets']) {
        final List<Object?> list => List<MarketSummary>.unmodifiable(
          list.map(MarketSummary.fromJson),
        ),
        _ => throw const FormatException('markets is not a list'),
      },
      nextCursor: cursor == null || cursor.isEmpty ? null : cursor,
    );
  }

  final List<MarketSummary> markets;

  /// Opaque: pass it back, with the same query, for the next page.
  final String? nextCursor;

  bool get hasMore => nextCursor != null;
}

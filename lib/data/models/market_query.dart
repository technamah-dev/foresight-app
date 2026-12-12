import 'package:flutter/foundation.dart';
import 'package:foresight/data/models/market.dart';

/// Server-side orders for the market list. Sent only when the server's
/// `marketSort` flag is on: without it the BFF rejects `sort`.
enum MarketSort {
  volume('volume'),
  closingSoon('close_time');

  MarketSort(this.apiValue);

  final String apiValue;
}

/// One search of the market list. Equal queries share a cache entry.
@immutable
final class MarketQuery {
  /// The search text is trimmed and cut to [maxSearchLength] characters;
  /// shorter than [minSearchLength], it is no search at all. [limit] is kept
  /// within 1 and [maxLimit].
  factory MarketQuery({
    MarketCategory? category,
    String? search,
    MarketSort? sort,
    int limit = defaultLimit,
  }) {
    final text = search?.trim() ?? '';
    final runes = text.runes;
    return MarketQuery._(
      category: category,
      search: runes.length < minSearchLength
          ? null
          : String.fromCharCodes(runes.take(maxSearchLength)),
      sort: sort,
      limit: limit.clamp(1, maxLimit),
    );
  }

  const MarketQuery._({
    required this.category,
    required this.search,
    required this.sort,
    required this.limit,
  });

  static const defaultLimit = 20;
  static const maxLimit = 100;
  static const minSearchLength = 2;

  /// The BFF's limit for `q`.
  static const maxSearchLength = 64;

  final MarketCategory? category;
  final String? search;
  final MarketSort? sort;
  final int limit;

  /// The query string for `GET /markets`. The BFF lists open markets unless
  /// told otherwise.
  Map<String, Object> queryParameters({String? cursor}) => <String, Object>{
    'category': ?category?.apiValue,
    'q': ?search,
    'sort': ?sort?.apiValue,
    'limit': limit,
    'cursor': ?cursor,
  };

  @override
  bool operator ==(Object other) =>
      other is MarketQuery &&
      other.category == category &&
      other.search == search &&
      other.sort == sort &&
      other.limit == limit;

  @override
  int get hashCode => Object.hash(category, search, sort, limit);
}

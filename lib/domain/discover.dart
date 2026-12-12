import 'package:foresight/data/models/market.dart';

/// What Home shows: one featured market and a trending list. The BFF has no
/// curation yet (Sprint 3 spec, S3-2), so the open markets of the first page
/// are ranked by 24-hour volume; ties keep the server's order.
final class Discover {
  const Discover({required this.featured, required this.trending});

  factory Discover.from(
    List<MarketSummary> markets, {
    int trendingCount = defaultTrendingCount,
  }) {
    final ranked =
        <(int, MarketSummary)>[
          for (final (index, market) in markets.indexed)
            if (market.isOpen) (index, market),
        ]..sort((a, b) {
          final byVolume = _volume(b.$2).compareTo(_volume(a.$2));
          return byVolume != 0 ? byVolume : a.$1.compareTo(b.$1);
        });
    return Discover(
      featured: ranked.isEmpty ? null : ranked.first.$2,
      trending: List<MarketSummary>.unmodifiable(
        ranked.skip(1).take(trendingCount).map((entry) => entry.$2),
      ),
    );
  }

  static const defaultTrendingCount = 5;

  final MarketSummary? featured;
  final List<MarketSummary> trending;

  bool get isEmpty => featured == null;

  /// Unknown volume ranks last.
  static int _volume(MarketSummary market) =>
      market.volume24h?.tenThousandths ?? -1;
}

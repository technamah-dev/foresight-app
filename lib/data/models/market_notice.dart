import 'package:foresight/data/models/alert.dart';
import 'package:foresight/data/models/json_reader.dart';

/// A triggered rule, independent of delivery to any particular device.
final class MarketNotice {
  const MarketNotice(this.event, {required this.read});
  factory MarketNotice.fromJson(Object? json) => MarketNotice(
    Alert.fromJson(json),
    read: JsonReader.of(json, 'notification').required<bool>('read'),
  );
  final Alert event;
  final bool read;
  MarketNotice asRead() => MarketNotice(event, read: true);
}

typedef NoticeFeed = ({List<MarketNotice> items, bool pushPaused});

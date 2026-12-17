import 'dart:convert';
import 'dart:math';

import 'package:foresight/core/utils/validators.dart';
import 'package:foresight/data/models/market_tick.dart';

/// One frame of the BFF's realtime protocol (`src/routes/ws.ts`): JSON text.
sealed class RealtimeMessage {
  const RealtimeMessage();

  /// Larger frames are dropped unread. The BFF sends and accepts at most
  /// 4 KiB.
  static const maxBytes = 4096;

  /// The BFF accepts 1 to 20 tickers per subscribe or unsubscribe.
  static const maxTickersPerMessage = 20;

  /// The error codes the BFF sends. Any other code reads as `unknown`, so
  /// server text never reaches a log.
  static const errorCodes = <String>{'bad_request', 'too_many_subscriptions'};

  /// Reads one frame. Binary, oversized, malformed and unknown frames are
  /// null. Never throws.
  static RealtimeMessage? parse(Object? frame) {
    if (frame is! String) return null;
    if (frame.length > maxBytes || utf8.encode(frame).length > maxBytes) {
      return null;
    }
    try {
      final json = jsonDecode(frame);
      if (json is! Map<String, Object?>) return null;
      return switch (json['type']) {
        'ticker' => TickerMessage(MarketTick.fromJson(json)),
        'subscribed' => SubscribedMessage(_tickers(json['tickers'])),
        'unsubscribed' => UnsubscribedMessage(_tickers(json['tickers'])),
        'error' => ErrorMessage(
          errorCodes.contains(json['code'])
              ? json['code']! as String
              : 'unknown',
        ),
        _ => null,
      };
    } on FormatException {
      return null;
    }
  }

  /// `{"op":"subscribe","tickers":[…]}` frames, 20 tickers at most in each.
  static List<String> subscribe(Iterable<String> tickers) =>
      _batch('subscribe', tickers);

  /// `{"op":"unsubscribe","tickers":[…]}` frames, 20 tickers at most in each.
  static List<String> unsubscribe(Iterable<String> tickers) =>
      _batch('unsubscribe', tickers);

  static List<String> _batch(String op, Iterable<String> tickers) {
    final all = tickers.toList();
    return <String>[
      for (var i = 0; i < all.length; i += maxTickersPerMessage)
        jsonEncode(<String, Object?>{
          'op': op,
          'tickers': all.sublist(i, min(i + maxTickersPerMessage, all.length)),
        }),
    ];
  }

  static List<String> _tickers(Object? value) => switch (value) {
    final List<Object?> list
        when list.every(
          (ticker) => ticker is String && Validators.isMarketTicker(ticker),
        ) =>
      List<String>.unmodifiable(list.cast<String>()),
    _ => throw const FormatException('tickers is not a list of tickers'),
  };
}

/// New prices for one market.
final class TickerMessage extends RealtimeMessage {
  const TickerMessage(this.tick);

  final MarketTick tick;
}

/// The tickers the server added; ones already subscribed are left out.
final class SubscribedMessage extends RealtimeMessage {
  const SubscribedMessage(this.tickers);

  final List<String> tickers;
}

final class UnsubscribedMessage extends RealtimeMessage {
  const UnsubscribedMessage(this.tickers);

  final List<String> tickers;
}

/// The server refused a frame: `bad_request`, `too_many_subscriptions` or
/// `unknown`.
final class ErrorMessage extends RealtimeMessage {
  const ErrorMessage(this.code);

  final String code;
}

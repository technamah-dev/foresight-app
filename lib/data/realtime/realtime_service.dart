import 'package:foresight/data/models/market_tick.dart';

/// Whether live prices are flowing.
enum RealtimeStatus {
  /// Connected, and the server has answered.
  live,

  /// Opening the socket.
  connecting,

  /// No socket: nothing is wanted, the app is in the background, the user is
  /// signed out, or the server cannot be reached. Screens poll instead.
  offline,
}

/// Live market prices, for display only.
abstract interface class RealtimeService {
  /// Ticks for [ticker], at most 4 a second. The first listener subscribes,
  /// and the last cancel unsubscribes. A ticker the server could not accept
  /// gives a stream that never emits.
  Stream<MarketTick> ticker(String ticker);

  RealtimeStatus get status;

  /// Each change of [status].
  Stream<RealtimeStatus> get statusChanges;
}

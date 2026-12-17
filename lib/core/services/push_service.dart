import 'package:foresight/core/utils/validators.dart';

/// Push notifications (Sprint 5 spec §4). Permission is asked when the user
/// turns on an alert, never at launch.
abstract interface class PushService {
  /// Whether notifications may be shown. Never asks.
  Future<bool> hasPermission();

  /// Asks the user; true when notifications are allowed.
  Future<bool> requestPermission();

  /// The device's push token, or null without permission or a provider.
  Future<String?> token();

  /// Invalidate this installation's token when its session ends. Best effort.
  Future<void> unregister();

  /// A new token, when the provider replaces the old one.
  Stream<String> get tokenRefreshes;

  /// The market of each alert notification the user taps, including the one
  /// that launched the app.
  Stream<String> get openedTickers;

  /// The market of each alert notification that arrives while the app is
  /// open.
  Stream<String> get receivedTickers;
}

/// The market ticker in an alert notification's data (`{type: alert,
/// ticker}`), or null for any other notification or a malformed ticker.
String? alertTicker(Map<String, Object?> data) => switch (data) {
  {'type': 'alert', 'ticker': final String ticker}
      when Validators.isMarketTicker(ticker) =>
    ticker,
  _ => null,
};

/// The push service in dev and wherever Firebase is down: it never has
/// permission, so alerts are saved but nothing is pushed, and the Alerts
/// screens say notifications are off.
final class UnavailablePushService implements PushService {
  const UnavailablePushService();

  @override
  Future<bool> hasPermission() async => false;

  @override
  Future<bool> requestPermission() async => false;

  @override
  Future<String?> token() async => null;

  @override
  Future<void> unregister() async {}

  @override
  Stream<String> get tokenRefreshes => const Stream<String>.empty();

  @override
  Stream<String> get openedTickers => const Stream<String>.empty();

  @override
  Stream<String> get receivedTickers => const Stream<String>.empty();
}

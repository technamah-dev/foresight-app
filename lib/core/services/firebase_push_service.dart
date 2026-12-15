import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:foresight/core/services/push_service.dart';
import 'package:foresight/core/utils/logger.dart';

/// Firebase Cloud Messaging's calls, behind a seam so [FirebasePushService]
/// can be tested without Firebase.
abstract interface class MessagingGateway {
  Future<AuthorizationStatus> permission();

  Future<AuthorizationStatus> requestPermission();

  Future<String?> token();

  Future<void> unregister();

  Stream<String> get tokenRefreshes;

  /// The notification the user tapped to launch the app, if any.
  Future<RemoteMessage?> initialMessage();

  /// Notifications the user taps while the app runs in the background.
  Stream<RemoteMessage> get openedMessages;

  /// Notifications that arrive while the app is open.
  Stream<RemoteMessage> get receivedMessages;
}

/// Resolves FirebaseMessaging.instance inside each call, because the getter
/// throws when Firebase is not initialised.
final class FirebaseMessagingGateway implements MessagingGateway {
  const FirebaseMessagingGateway();

  // Platform one-liners: covered by the manual device check, not unit tests.
  @override
  Future<AuthorizationStatus> permission() async =>
      (await FirebaseMessaging.instance.getNotificationSettings())
          .authorizationStatus;

  @override
  Future<AuthorizationStatus> requestPermission() async =>
      (await FirebaseMessaging.instance.requestPermission())
          .authorizationStatus;

  // The FCM registration token, which the backend's Admin SDK sends to.
  // FlutterFire 17 deprecates it for Firebase Installation IDs (`register()`
  // and `onRegistered`), which need a sender that targets them.
  // TODO(backend): move to installation IDs with the backend's sender (S5-1).
  @override
  // ignore: deprecated_member_use, see the note above
  Future<String?> token() => FirebaseMessaging.instance.getToken();

  @override
  // The sender still uses registration tokens, not installation IDs.
  // ignore: deprecated_member_use, see token()
  Future<void> unregister() => FirebaseMessaging.instance.deleteToken();

  @override
  Stream<String> get tokenRefreshes =>
      // ignore: deprecated_member_use, see token()
      FirebaseMessaging.instance.onTokenRefresh;

  @override
  Future<RemoteMessage?> initialMessage() =>
      FirebaseMessaging.instance.getInitialMessage();

  @override
  Stream<RemoteMessage> get openedMessages =>
      FirebaseMessaging.onMessageOpenedApp;

  @override
  Stream<RemoteMessage> get receivedMessages => FirebaseMessaging.onMessage;
}

/// Push through Firebase Cloud Messaging, for staging and prod (Sprint 5
/// spec §1). The app asks for permission when the user turns on an alert,
/// never at launch. Never throws, and never logs a token.
final class FirebasePushService implements PushService {
  FirebasePushService({
    this._gateway = const FirebaseMessagingGateway(),
    this._logger = const SilentLogger(),
  });

  final MessagingGateway _gateway;
  final AppLogger _logger;

  @override
  Future<bool> hasPermission() => _allowed(_gateway.permission, 'read');

  @override
  Future<bool> requestPermission() =>
      _allowed(_gateway.requestPermission, 'request');

  @override
  Future<String?> token() async {
    try {
      return await _gateway.token();
    } on Object catch (error) {
      _logger.warning('push token unavailable: ${error.runtimeType}');
      return null;
    }
  }

  @override
  Future<void> unregister() async {
    try {
      await _gateway.unregister().timeout(const Duration(seconds: 5));
    } on Object catch (error) {
      _logger.warning('push unregister failed: ${error.runtimeType}');
    }
  }

  @override
  Stream<String> get tokenRefreshes =>
      _open(() => _gateway.tokenRefreshes, 'token refreshes');

  @override
  Stream<String> get openedTickers async* {
    final launchedBy = await _launchedBy();
    if (launchedBy != null) yield launchedBy;
    yield* _tickers(_open(() => _gateway.openedMessages, 'taps'));
  }

  @override
  Stream<String> get receivedTickers =>
      _tickers(_open(() => _gateway.receivedMessages, 'messages'));

  /// A stream Firebase cannot open is empty.
  Stream<T> _open<T>(Stream<T> Function() open, String name) {
    try {
      return open();
    } on Object catch (error) {
      _logger.warning('push $name unavailable: ${error.runtimeType}');
      return Stream<T>.empty();
    }
  }

  Future<bool> _allowed(
    Future<AuthorizationStatus> Function() read,
    String step,
  ) async {
    try {
      return switch (await read()) {
        AuthorizationStatus.authorized ||
        AuthorizationStatus.provisional => true,
        AuthorizationStatus.denied ||
        AuthorizationStatus.deniedPermanently ||
        AuthorizationStatus.notDetermined => false,
      };
    } on Object catch (error) {
      _logger.warning('push permission $step failed: ${error.runtimeType}');
      return false;
    }
  }

  /// The market of the alert that launched the app, if one did.
  Future<String?> _launchedBy() async {
    try {
      final message = await _gateway.initialMessage();
      return message == null ? null : alertTicker(message.data);
    } on Object catch (error) {
      _logger.warning('push launch message unavailable: ${error.runtimeType}');
      return null;
    }
  }

  static Stream<String> _tickers(Stream<RemoteMessage> messages) => messages
      .map((message) => alertTicker(message.data))
      .where((ticker) => ticker != null)
      .cast<String>();
}

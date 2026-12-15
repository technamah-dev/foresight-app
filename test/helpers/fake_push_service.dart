import 'dart:async';

import 'package:foresight/core/services/push_service.dart';

/// A [PushService] whose permission, token and notifications the test sets.
class FakePushService implements PushService {
  FakePushService({
    this.permitted = false,
    this.grantOnRequest = true,
    this.currentToken = 'fake-push-token',
  });

  bool permitted;

  /// What the user answers when asked.
  bool grantOnRequest;
  String? currentToken;
  int requests = 0;
  int unregistrations = 0;
  Completer<void>? unregisterGate;

  @override
  Future<void> unregister() async {
    unregistrations++;
    await unregisterGate?.future;
  }

  final StreamController<String> refreshes =
      StreamController<String>.broadcast();
  final StreamController<String> opened = StreamController<String>.broadcast();
  final StreamController<String> received =
      StreamController<String>.broadcast();

  @override
  Future<bool> hasPermission() async => permitted;

  @override
  Future<bool> requestPermission() async {
    requests++;
    return permitted = permitted || grantOnRequest;
  }

  @override
  Future<String?> token() async => permitted ? currentToken : null;

  @override
  Stream<String> get tokenRefreshes => refreshes.stream;

  @override
  Stream<String> get openedTickers => opened.stream;

  @override
  Stream<String> get receivedTickers => received.stream;

  Future<void> close() async {
    await refreshes.close();
    await opened.close();
    await received.close();
  }
}

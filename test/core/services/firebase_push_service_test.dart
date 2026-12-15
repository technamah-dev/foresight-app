import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/services/firebase_push_service.dart';
import 'package:foresight/core/services/push_service.dart';

import '../../helpers/recording_logger.dart';

const _bitcoin = 'SAMPLE-BTC-27JAN-100K';
const _inflation = 'SAMPLE-CPI-27JAN';
const _token = 'fcm-token-sample';

RemoteMessage _alert(String ticker) =>
    RemoteMessage(data: <String, dynamic>{'type': 'alert', 'ticker': ticker});

/// Firebase Cloud Messaging as the service sees it.
final class _Gateway implements MessagingGateway {
  AuthorizationStatus status = AuthorizationStatus.notDetermined;
  AuthorizationStatus answer = AuthorizationStatus.authorized;
  RemoteMessage? launch;
  Exception? failure;
  Exception? streamFailure;
  int requests = 0;
  int unregistrations = 0;

  @override
  Future<void> unregister() async {
    unregistrations++;
    _fail();
  }

  final StreamController<String> refreshes =
      StreamController<String>.broadcast();
  final StreamController<RemoteMessage> opened =
      StreamController<RemoteMessage>.broadcast();
  final StreamController<RemoteMessage> received =
      StreamController<RemoteMessage>.broadcast();

  void _fail() {
    if (failure case final failure?) throw failure;
  }

  Stream<T> _open<T>(Stream<T> stream) {
    if (streamFailure case final failure?) throw failure;
    return stream;
  }

  @override
  Future<AuthorizationStatus> permission() async {
    _fail();
    return status;
  }

  @override
  Future<AuthorizationStatus> requestPermission() async {
    requests++;
    _fail();
    return status = answer;
  }

  @override
  Future<String?> token() async {
    _fail();
    return _token;
  }

  @override
  Stream<String> get tokenRefreshes => _open(refreshes.stream);

  @override
  Future<RemoteMessage?> initialMessage() async {
    _fail();
    return launch;
  }

  @override
  Stream<RemoteMessage> get openedMessages => _open(opened.stream);

  @override
  Stream<RemoteMessage> get receivedMessages => _open(received.stream);

  Future<void> close() async {
    await refreshes.close();
    await opened.close();
    await received.close();
  }
}

void main() {
  late _Gateway gateway;
  late RecordingLogger logger;
  late FirebasePushService push;

  setUp(() {
    gateway = _Gateway();
    logger = RecordingLogger();
    push = FirebasePushService(gateway: gateway, logger: logger);
  });

  tearDown(() => gateway.close());

  test('token deletion is best effort and never logs the token', () async {
    await push.unregister();
    gateway.failure = Exception(_token);
    await push.unregister();
    expect(gateway.unregistrations, 2);
    expect(logger.lines.single, isNot(contains(_token)));
  });

  test('allowed or provisional permits; anything else does not', () async {
    final permits = <AuthorizationStatus, bool>{};
    for (final status in AuthorizationStatus.values) {
      gateway.status = status;
      permits[status] = await push.hasPermission();
    }

    expect(permits, <AuthorizationStatus, bool>{
      AuthorizationStatus.authorized: true,
      AuthorizationStatus.denied: false,
      AuthorizationStatus.notDetermined: false,
      AuthorizationStatus.provisional: true,
      AuthorizationStatus.deniedPermanently: false,
    });
    expect(gateway.requests, 0);
  });

  test('requestPermission asks and reports the answer', () async {
    expect(await push.requestPermission(), isTrue);
    gateway.answer = AuthorizationStatus.denied;
    expect(await push.requestPermission(), isFalse);

    expect(gateway.requests, 2);
  });

  test('the token and its refreshes come from Firebase', () async {
    final refreshed = <String>[];
    final listening = push.tokenRefreshes.listen(refreshed.add);

    gateway.refreshes.add('fcm-token-new');
    await pumpEventQueue();

    expect(await push.token(), _token);
    expect(refreshed, <String>['fcm-token-new']);
    await listening.cancel();
  });

  test('a tap opens its market: the launching alert first', () async {
    gateway.launch = _alert(_bitcoin);
    final opened = <String>[];
    final listening = push.openedTickers.listen(opened.add);
    await pumpEventQueue();

    gateway.opened
      ..add(_alert(_inflation))
      ..add(const RemoteMessage(data: <String, dynamic>{'type': 'promo'}))
      ..add(_alert('../not-a-ticker'));
    await pumpEventQueue();

    expect(opened, <String>[_bitcoin, _inflation]);
    await listening.cancel();
  });

  test('no launching alert: only taps', () async {
    gateway.launch = const RemoteMessage(
      data: <String, dynamic>{'type': 'promo'},
    );
    final opened = <String>[];
    final listening = push.openedTickers.listen(opened.add);
    await pumpEventQueue();

    gateway.opened.add(_alert(_inflation));
    await pumpEventQueue();

    expect(opened, <String>[_inflation]);
    await listening.cancel();
  });

  test('alerts arriving while open give their markets', () async {
    final received = <String>[];
    final listening = push.receivedTickers.listen(received.add);

    gateway.received
      ..add(_alert(_bitcoin))
      ..add(const RemoteMessage());
    await pumpEventQueue();

    expect(received, <String>[_bitcoin]);
    await listening.cancel();
  });

  test('Firebase failing: no permission, no token, no launching alert; '
      'the logs name no token', () async {
    gateway
      ..launch = _alert(_bitcoin)
      ..failure = Exception('messaging unavailable: $_token');
    final opened = <String>[];
    final listening = push.openedTickers.listen(opened.add);

    expect(await push.hasPermission(), isFalse);
    expect(await push.requestPermission(), isFalse);
    expect(await push.token(), isNull);
    gateway.opened.add(_alert(_inflation));
    await pumpEventQueue();

    expect(opened, <String>[_inflation]);
    expect(logger.lines, hasLength(4));
    expect(logger.lines.join('\n'), isNot(contains(_token)));
    await listening.cancel();
  });

  test('a stream Firebase cannot open is empty', () async {
    gateway.streamFailure = Exception('messaging unavailable');

    expect(await push.tokenRefreshes.toList(), isEmpty);
    expect(await push.openedTickers.toList(), isEmpty);
    expect(await push.receivedTickers.toList(), isEmpty);
    expect(logger.lines, hasLength(3));
  });

  test('by default it reaches Firebase through its gateway', () {
    expect(const FirebaseMessagingGateway(), isA<MessagingGateway>());
    expect(FirebasePushService(), isA<PushService>());
  });
}

// The production connector against a real local WebSocket server.
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/data/realtime/web_socket_realtime_service.dart';

void main() {
  late HttpServer server;
  late Uri url;
  late int clients;

  HttpClient createClient() {
    clients++;
    return HttpClient();
  }

  setUp(() async {
    clients = 0;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    url = Uri.parse('ws://127.0.0.1:${server.port}/v1/ws');
  });

  tearDown(() => server.close(force: true));

  Matcher refused(Object? statusCode) => throwsA(
    isA<RealtimeConnectException>().having(
      (error) => error.statusCode,
      'statusCode',
      statusCode,
    ),
  );

  test('upgrades with the headers; frames flow both ways', () async {
    final request = Completer<HttpRequest>();
    final fromClient = Completer<Object?>();
    final serverDone = Completer<void>();
    server.listen((incoming) async {
      request.complete(incoming);
      final socket = await WebSocketTransformer.upgrade(incoming);
      socket
        ..add('{"type":"subscribed","tickers":[]}')
        ..listen(fromClient.complete, onDone: serverDone.complete);
    });

    final socket = await ioRealtimeConnector(createClient)(
      url,
      <String, String>{
        'Authorization': 'Bearer token-1',
        'X-Firebase-AppCheck': 'check-1',
      },
    );

    final upgrade = await request.future;
    expect(upgrade.headers.value('authorization'), 'Bearer token-1');
    expect(upgrade.headers.value('x-firebase-appcheck'), 'check-1');
    expect(upgrade.uri.path, '/v1/ws');
    expect(upgrade.uri.hasQuery, isFalse);
    expect(clients, 1, reason: 'the given client opens the socket');

    final frames = <Object?>[];
    final first = Completer<void>();
    final clientDone = Completer<void>();
    socket.frames.listen((frame) {
      frames.add(frame);
      if (!first.isCompleted) first.complete();
    }, onDone: clientDone.complete);
    await first.future;
    expect(frames, <Object?>['{"type":"subscribed","tickers":[]}']);

    socket.send('{"op":"subscribe","tickers":["A"]}');
    expect(await fromClient.future, '{"op":"subscribe","tickers":["A"]}');

    await socket.close();
    await clientDone.future;
    await serverDone.future;
  });

  test('a refused upgrade reports its HTTP status', () async {
    server.listen((request) {
      request.response
        ..statusCode = HttpStatus.serviceUnavailable
        ..write('{"error":{"code":"realtime_disabled"}}');
      unawaited(request.response.close());
    });

    await expectLater(
      ioRealtimeConnector(createClient)(url, const <String, String>{}),
      refused(503),
    );
  });

  test('no server, no status', () async {
    await server.close(force: true);

    await expectLater(
      ioRealtimeConnector(createClient)(url, const <String, String>{}),
      refused(isNull),
    );
  });

  test('a server that never answers times out', () async {
    server.listen((_) {});

    await expectLater(
      ioRealtimeConnector(
        createClient,
        connectTimeout: const Duration(milliseconds: 200),
      )(url, const <String, String>{}),
      refused(isNull),
    );
  });

  test('the exception names only the status', () {
    expect(
      const RealtimeConnectException(503).toString(),
      'RealtimeConnectException(503)',
    );
    expect(
      const RealtimeConnectException().toString(),
      'RealtimeConnectException(null)',
    );
  });
}

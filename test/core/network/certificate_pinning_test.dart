import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/errors/app_exception.dart';
import 'package:foresight/core/network/api_client.dart';
import 'package:foresight/core/network/certificate_pinning.dart';

import '../../helpers/tls_fixtures.dart';

/// A valid pin (base64 of 32 bytes) that matches no fixture: the backup pin.
final String _backupPin = base64.encode(List<int>.filled(32, 7));

Uint8List _der(String pem) {
  final body = pem
      .split('\n')
      .where((line) => line.isNotEmpty && !line.startsWith('-----'))
      .join();
  return base64.decode(body);
}

/// A TLS server on 127.0.0.1 presenting the given certificate; counts the
/// HTTP requests that reach it.
final class _TlsServer {
  _TlsServer._(this._server);

  static Future<_TlsServer> start(String certPem, String keyPem) async {
    final context = SecurityContext()
      ..useCertificateChainBytes(utf8.encode(certPem))
      ..usePrivateKeyBytes(utf8.encode(keyPem));
    final server = await HttpServer.bindSecure(
      InternetAddress.loopbackIPv4,
      0,
      context,
    );
    final tls = _TlsServer._(server);
    server.listen((request) async {
      tls.requests++;
      tls.authorizationHeaders.add(
        request.headers.value(HttpHeaders.authorizationHeader),
      );
      request.response
        ..statusCode = 200
        ..headers.contentType = ContentType.json
        ..write('{"ok": true}');
      await request.response.close();
    });
    return tls;
  }

  final HttpServer _server;
  int requests = 0;
  final List<String?> authorizationHeaders = <String?>[];

  String get host => '127.0.0.1';

  String url(String path) => 'https://$host:${_server.port}$path';

  Future<void> close() => _server.close(force: true);
}

DioApiClient _client(CertificatePinner pinner) =>
    DioApiClient(Dio()..httpClientAdapter = pinner.createAdapter());

// Self-signed fixtures: skip CA validation in tests only. The pin check does
// not depend on it and still runs.
CertificatePinner _pinner(PinningConfig config) =>
    CertificatePinner(config, onBadCertificate: (_) => true);

void main() {
  group('CertificatePinner.spkiSha256Base64', () {
    test('equals the openssl pins of the fixtures', () {
      expect(CertificatePinner.spkiSha256Base64(_der(goodCertPem)), goodPin);
      expect(CertificatePinner.spkiSha256Base64(_der(otherCertPem)), otherPin);
    });

    test('throws FormatException for malformed DER', () {
      final good = _der(goodCertPem);
      final malformed = <Uint8List>[
        Uint8List(0),
        Uint8List.fromList(<int>[0x30]),
        // Not a SEQUENCE.
        Uint8List.fromList(<int>[0x02, 0x01, 0x00]),
        // Indefinite length.
        Uint8List.fromList(<int>[0x30, 0x80, 0x00, 0x00]),
        // Length longer than the data.
        Uint8List.fromList(<int>[0x30, 0x05, 0x30, 0x00]),
        // Truncated certificate.
        Uint8List.sublistView(good, 0, good.length ~/ 2),
        // tbsCertificate that is not a SEQUENCE.
        Uint8List.fromList(<int>[0x30, 0x03, 0x02, 0x01, 0x00]),
        // tbsCertificate too short to hold a SubjectPublicKeyInfo.
        Uint8List.fromList(<int>[0x30, 0x05, 0x30, 0x03, 0x02, 0x01, 0x00]),
      ];
      for (final (index, der) in malformed.indexed) {
        expect(
          () => CertificatePinner.spkiSha256Base64(der),
          throwsFormatException,
          reason: 'case $index',
        );
      }
    });
  });

  group('PinningConfig', () {
    test('a single pin is refused: a backup is required', () {
      expect(
        () => PinningConfig(hosts: <String>{'api.example'}, pins: {goodPin}),
        throwsArgumentError,
      );
    });

    test('a pin that is not base64 of 32 bytes is refused', () {
      for (final pin in <String>[
        'not base64!',
        base64.encode(List<int>.filled(16, 1)),
        base64.encode(List<int>.filled(33, 1)),
      ]) {
        expect(
          () => PinningConfig(
            hosts: <String>{'api.example'},
            pins: <String>{goodPin, pin},
          ),
          throwsArgumentError,
          reason: pin,
        );
      }
    });

    test('pins without hosts are refused', () {
      expect(
        () => PinningConfig(hosts: <String>{}, pins: {goodPin, otherPin}),
        throwsArgumentError,
      );
    });

    test('disabled and empty configs are not enforced', () {
      const disabled = PinningConfig.disabled();
      expect(disabled.isEnforced, isFalse);
      expect(disabled.appliesTo('api.example'), isFalse);

      final empty = PinningConfig(
        hosts: <String>{'api.example'},
        pins: const <String>{},
      );
      expect(empty.isEnforced, isFalse);
      expect(empty.appliesTo('api.example'), isFalse);
    });

    test('applies to its exact hosts only', () {
      final config = PinningConfig(
        hosts: <String>{'api.example'},
        pins: {goodPin, otherPin},
      );
      expect(config.isEnforced, isTrue);
      expect(config.appliesTo('api.example'), isTrue);
      expect(config.appliesTo('evil.api.example'), isFalse);
      expect(config.appliesTo('API.EXAMPLE.org'), isFalse);
    });

    test('hosts and pins cannot be changed afterwards', () {
      final config = PinningConfig(
        hosts: <String>{'api.example'},
        pins: {goodPin, otherPin},
      );
      expect(() => config.pins.add(_backupPin), throwsUnsupportedError);
      expect(() => config.hosts.add('x'), throwsUnsupportedError);
    });
  });

  group('CertificatePinner.matches', () {
    final pinner = CertificatePinner(
      PinningConfig(
        hosts: <String>{'api.example'},
        pins: {goodPin, _backupPin},
      ),
    );

    test('true for a pinned key, false for any other', () {
      expect(pinner.matches(_der(goodCertPem)), isTrue);
      expect(pinner.matches(_der(otherCertPem)), isFalse);
      expect(pinner.matches(Uint8List.fromList(<int>[1, 2, 3])), isFalse);
    });
  });

  group('CertificatePinner against a local TLS server', () {
    late _TlsServer server;

    setUp(() async => server = await _TlsServer.start(goodCertPem, goodKeyPem));
    tearDown(() => server.close());

    test(
      'a server whose key matches no pin is rejected before any HTTP byte',
      () async {
        final client = _client(
          _pinner(
            PinningConfig(hosts: {server.host}, pins: {otherPin, _backupPin}),
          ),
        );

        await expectLater(
          client.get(server.url('/v1/me')),
          throwsA(isA<CertificatePinningException>()),
        );
        // The request, with its Authorization header, never reached it.
        expect(server.requests, 0);
      },
    );

    test('the rejection does not depend on the request', () async {
      final client = _client(
        _pinner(
          PinningConfig(hosts: {server.host}, pins: {otherPin, _backupPin}),
        ),
      );

      await expectLater(
        client.post(server.url('/v1/practice/orders'), body: <String, int>{}),
        throwsA(isA<CertificatePinningException>()),
      );
      await expectLater(
        client.get(server.url('/v1/markets')),
        throwsA(isA<CertificatePinningException>()),
      );
      expect(server.requests, 0);
    });

    test('a server whose key matches the primary pin is accepted', () async {
      final client = _client(
        _pinner(
          PinningConfig(hosts: {server.host}, pins: {goodPin, _backupPin}),
        ),
      );

      expect(await client.get(server.url('/v1/me')), <String, Object?>{
        'ok': true,
      });
      expect(server.requests, 1);
    });

    test('a server whose key matches the backup pin is accepted', () async {
      final client = _client(
        _pinner(PinningConfig(hosts: {server.host}, pins: {otherPin, goodPin})),
      );

      expect(await client.get(server.url('/v1/me')), isNotNull);
    });

    test(
      'the app client refuses a different WebSocket upgrade origin',
      () async {
        final pinner = CertificatePinner(
          const PinningConfig.disabled(),
          allowedOrigin: Uri.https('api.example', '/v1'),
        );
        final client = pinner.createHttpClient();
        addTearDown(() => client.close(force: true));
        await expectLater(
          client.getUrl(Uri.https('other.invalid', '/v1/ws')),
          throwsA(isA<CertificatePinningException>()),
        );
      },
    );

    test('a host outside the pinned hosts is not pin-checked', () async {
      final client = _client(
        _pinner(
          PinningConfig(
            hosts: <String>{'api.example'},
            pins: {otherPin, _backupPin},
          ),
        ),
      );

      expect(await client.get(server.url('/v1/me')), isNotNull);
      expect(server.requests, 1);
    });

    test('without the test hook, CA validation still rejects the '
        'self-signed server', () async {
      final client = _client(
        CertificatePinner(
          PinningConfig(hosts: {server.host}, pins: {goodPin, _backupPin}),
        ),
      );

      await expectLater(
        client.get(server.url('/v1/me')),
        throwsA(isA<AppException>()),
      );
      expect(server.requests, 0);
    });
  });

  group('CertificatePinner.createHttpClient', () {
    test('refuses plain http', () async {
      final client = _client(
        _pinner(
          PinningConfig(
            hosts: <String>{'127.0.0.1'},
            pins: {goodPin, otherPin},
          ),
        ),
      );

      await expectLater(
        client.get('http://127.0.0.1:9/v1/me'),
        throwsA(isA<CertificatePinningException>()),
      );
    });

    test('createAdapter builds a Dio adapter', () {
      final pinner = CertificatePinner(const PinningConfig.disabled());
      expect(pinner.createAdapter(), isA<HttpClientAdapter>());
    });
  });
}

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter/foundation.dart';
import 'package:foresight/core/errors/app_exception.dart';

// TODO(owner): choose Cloud Run trust anchors or a controlled key (S7-3).

/// Public-key pins for our API hosts.
///
/// A pin is base64(SHA-256(DER SubjectPublicKeyInfo)) of the server's leaf
/// certificate, the classic HPKP `pin-sha256`. Compute one with:
///
/// ```sh
/// openssl s_client -connect HOST:443 -servername HOST </dev/null 2>/dev/null \
///   | openssl x509 -pubkey -noout | openssl pkey -pubin -outform der \
///   | openssl dgst -sha256 -binary | base64
/// ```
///
/// Rotation plan: ship two pins, the current key and a pre-generated backup
/// key held offline. Before rotating the server key, release an app version
/// whose pin set contains the new key, and keep the old pin until that
/// version's adoption is high enough. Never ship a single pin.
final class PinningConfig {
  /// [hosts]: exact host names the pins apply to. [pins]: primary + backup.
  /// Throws ArgumentError when exactly one pin is given (a backup is
  /// required), when a pin is not base64 of 32 bytes, or when pins are given
  /// with no hosts.
  PinningConfig({required Set<String> hosts, required Set<String> pins})
    : hosts = Set<String>.unmodifiable(hosts),
      pins = Set<String>.unmodifiable(pins) {
    if (pins.length == 1) {
      throw ArgumentError.value(
        pins.length,
        'pins',
        'a backup pin is required',
      );
    }
    for (final pin in pins) {
      if (!_isSha256Base64(pin)) {
        throw ArgumentError.value(
          pin,
          'pins',
          'must be base64 of a 32-byte SHA-256 digest',
        );
      }
    }
    if (pins.isNotEmpty && hosts.isEmpty) {
      throw ArgumentError.value(
        hosts.length,
        'hosts',
        'pins need at least one host',
      );
    }
  }

  /// No pinning (dev with mock data, and staging/prod until pins exist).
  const PinningConfig.disabled()
    : hosts = const <String>{},
      pins = const <String>{};

  final Set<String> hosts;
  final Set<String> pins;

  /// True when pins are configured. Enforcement switches on automatically
  /// as soon as staging/prod get a primary and a backup pin.
  bool get isEnforced => pins.isNotEmpty;

  bool appliesTo(String host) => isEnforced && hosts.contains(host);

  static bool _isSha256Base64(String pin) {
    try {
      return base64.decode(pin).length == 32;
    } on FormatException {
      return false;
    }
  }
}

/// Checks the server's public key against [PinningConfig] right after the
/// TLS handshake, before any HTTP byte (and so before the Authorization
/// header) is written.
///
/// Dart's `HttpClient` ignores Android's network security config and iOS pin
/// settings, so pinning happens here. Dio's `validateCertificate` is not
/// used because it runs after the request has already been sent.
final class CertificatePinner {
  /// `context` and `onBadCertificate` exist for tests only (self-signed
  /// fixtures); production passes neither, so normal CA and host-name
  /// validation always run before the pin check.
  CertificatePinner(
    this.config, {
    this._allowedOrigin,
    @visibleForTesting this._context,
    @visibleForTesting this._onBadCertificate,
  });

  final PinningConfig config;

  /// Also restrict the destination of WebSocket upgrades and redirects.
  final Uri? _allowedOrigin;
  final SecurityContext? _context;
  final bool Function(X509Certificate certificate)? _onBadCertificate;

  /// base64(SHA-256(SubjectPublicKeyInfo DER)) of an X.509 DER certificate.
  /// Throws FormatException for malformed DER.
  static String spkiSha256Base64(Uint8List certificateDer) => base64.encode(
    sha256.convert(_subjectPublicKeyInfo(certificateDer)).bytes,
  );

  bool matches(Uint8List certificateDer) {
    try {
      return config.pins.contains(spkiSha256Base64(certificateDer));
    } on FormatException {
      return false;
    }
  }

  /// HTTPS only (an http:// URI throws CertificatePinningException), proxy
  /// forced to DIRECT, and, for hosts where [PinningConfig.appliesTo] is true,
  /// the pin checked right after the TLS handshake and before any HTTP byte is
  /// written. On mismatch the socket is destroyed and
  /// CertificatePinningException is thrown. Sprint 3 reuses this client for
  /// the WebSocket (`IOWebSocketChannel.connect(..., customClient:)`).
  HttpClient createHttpClient() => HttpClient(context: _context)
    // A proxy would see the traffic before the pin check; always go direct.
    ..findProxy = ((_) => 'DIRECT')
    ..connectionFactory = _connect;

  /// IOHttpClientAdapter(createHttpClient: createHttpClient).
  HttpClientAdapter createAdapter() =>
      IOHttpClientAdapter(createHttpClient: createHttpClient);

  Future<ConnectionTask<Socket>> _connect(
    Uri uri,
    String? proxyHost,
    int? proxyPort,
  ) async {
    // dart:io's WebSocket client also arrives here with an https URI.
    if (uri.scheme != 'https' ||
        (_allowedOrigin != null && uri.origin != _allowedOrigin.origin)) {
      throw const CertificatePinningException();
    }
    final task = await SecureSocket.startConnect(
      uri.host,
      uri.port,
      context: _context,
      onBadCertificate: _onBadCertificate,
    );
    if (!config.appliesTo(uri.host)) {
      return ConnectionTask.fromSocket(task.socket, task.cancel);
    }
    return ConnectionTask.fromSocket(
      task.socket.then((socket) {
        final der = socket.peerCertificate?.der;
        if (der == null || !matches(der)) {
          socket.destroy();
          throw const CertificatePinningException();
        }
        return socket;
      }),
      task.cancel,
    );
  }

  /// Returns the full SubjectPublicKeyInfo TLV of an X.509 certificate:
  /// Certificate SEQUENCE → tbsCertificate SEQUENCE → optional [0] version,
  /// serial, signature, issuer, validity, subject → SubjectPublicKeyInfo.
  static Uint8List _subjectPublicKeyInfo(Uint8List der) {
    const sequence = 0x30;
    const explicitVersion = 0xA0;
    final certificate = _readTlv(der, 0, der.length);
    if (certificate.tag != sequence) {
      throw const FormatException('certificate is not a SEQUENCE');
    }
    final tbs = _readTlv(der, certificate.start, certificate.end);
    if (tbs.tag != sequence) {
      throw const FormatException('tbsCertificate is not a SEQUENCE');
    }
    var offset = tbs.start;
    final first = _readTlv(der, offset, tbs.end);
    if (first.tag == explicitVersion) offset = first.end;
    // serial, signature, issuer, validity, subject
    for (var i = 0; i < 5; i++) {
      offset = _readTlv(der, offset, tbs.end).end;
    }
    final spki = _readTlv(der, offset, tbs.end);
    if (spki.tag != sequence) {
      throw const FormatException('SubjectPublicKeyInfo is not a SEQUENCE');
    }
    return Uint8List.sublistView(der, offset, spki.end);
  }

  /// Reads one DER tag-length-value starting at [at], which must end at or
  /// before [limit]. `start` is where the value starts, `end` where it ends.
  static ({int tag, int start, int end}) _readTlv(
    Uint8List der,
    int at,
    int limit,
  ) {
    if (at < 0 || at + 2 > limit) {
      throw const FormatException('truncated DER header');
    }
    final tag = der[at];
    var length = der[at + 1];
    var start = at + 2;
    if (length & 0x80 != 0) {
      final count = length & 0x7f;
      if (count == 0 || count > 4 || start + count > limit) {
        throw const FormatException('unsupported DER length');
      }
      length = 0;
      for (var i = 0; i < count; i++) {
        length = (length << 8) | der[start + i];
      }
      start += count;
    }
    final end = start + length;
    if (end > limit) throw const FormatException('truncated DER value');
    return (tag: tag, start: start, end: end);
  }
}

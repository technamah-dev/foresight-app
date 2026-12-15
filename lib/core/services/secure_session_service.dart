import 'dart:async';

import 'package:foresight/core/errors/app_exception.dart';
import 'package:foresight/core/security/secure_storage_service.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:foresight/core/utils/logger.dart';

/// The real session.
///
/// Tokens live in secure storage and in memory; the server-decided flags live
/// in memory only (the server is asked again after a restart). Signed in
/// means a refresh token is held. No token ever appears in a log line or a
/// `toString`.
final class SecureSessionService implements SessionManager {
  SecureSessionService({
    required this._storage,
    required this._tokenApi,
    this._logger = const SilentLogger(),
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  /// The logout call is best-effort; sign-out never waits longer than this.
  static const logoutTimeout = Duration(seconds: 5);

  final SecureStorageService _storage;
  final AuthTokenApi _tokenApi;
  final AppLogger _logger;
  final DateTime Function() _now;

  final StreamController<SessionEvent> _events =
      StreamController<SessionEvent>.broadcast();

  String? _accessToken;
  String? _refreshToken;
  DateTime? _expiresAt;

  bool _hasAcceptedCurrentDisclosures = false;
  bool _isRealMoneyEligible = false;
  bool _isPro = false;

  Future<bool>? _refreshing;

  // Bumped on every sign-in, sign-out and expiry, so a refresh that finishes
  // after one of them cannot write its tokens back.
  int _generation = 0;

  @override
  int get sessionGeneration => _generation;

  @override
  bool get isAuthenticated => _refreshToken != null;

  @override
  bool get hasAcceptedCurrentDisclosures => _hasAcceptedCurrentDisclosures;

  @override
  bool get isRealMoneyEligible => _isRealMoneyEligible;

  @override
  bool get isPro => _isPro;

  @override
  String? get accessToken => isAuthenticated ? _accessToken : null;

  @override
  Stream<SessionEvent> get events => _events.stream;

  @override
  bool accessTokenExpiresWithin(Duration leeway) {
    if (!isAuthenticated) return false;
    final expiresAt = _expiresAt;
    if (_accessToken == null || expiresAt == null) return true;
    return !_now().toUtc().add(leeway).isBefore(expiresAt);
  }

  @override
  Future<void> restore() async {
    final refresh = await _read(SecureKey.refreshToken);
    final access = await _read(SecureKey.accessToken);
    final expiry = await _read(SecureKey.accessTokenExpiresAt);
    if (refresh == null || refresh.isEmpty) {
      _clearMemory();
      if (access != null || expiry != null) {
        // Leftovers of an interrupted sign-in or sign-out.
        await _deleteTokens();
      }
      _logger.info('session restored: signed out');
      return;
    }
    _refreshToken = refresh;
    _accessToken = (access == null || access.isEmpty) ? null : access;
    // Unreadable means expired: the first authenticated call refreshes.
    _expiresAt = expiry == null ? null : DateTime.tryParse(expiry)?.toUtc();
    _logger.info('session restored: signed in');
  }

  @override
  Future<void> signIn(AuthTokens tokens) async {
    try {
      await _persist(tokens);
    } on Object {
      // Leave nothing half-written behind; the caller shows the failure.
      await _deleteTokens();
      rethrow;
    }
    _generation++;
    _refreshing = null;
    _clearMemory();
    _setTokens(tokens);
    _logger.info('signed in');
    _events.add(SessionEvent.signedIn);
  }

  @override
  Future<bool> refreshTokens() {
    if (!isAuthenticated) return Future<bool>.value(false);
    final inFlight = _refreshing;
    if (inFlight != null) return inFlight;
    late final Future<bool> refresh;
    refresh = _refresh().whenComplete(() {
      // A sign-in or sign-out may have started a newer refresh meanwhile.
      if (identical(_refreshing, refresh)) _refreshing = null;
    });
    return _refreshing = refresh;
  }

  @override
  Future<void> signOut({bool allDevices = false}) async {
    final refresh = _refreshToken;
    // Ended before the first await: nothing can refresh this session while
    // the logout call runs.
    _endSession();
    if (refresh != null) {
      try {
        await _tokenApi
            .logout(refreshToken: refresh, allDevices: allDevices)
            .timeout(logoutTimeout);
      } on Object catch (error) {
        _logger.warning('logout call failed: ${error.runtimeType}');
      }
    }
    // DeviceRegistration and the in-memory caches observe signedOut
    // and expired, including sign-out after account deletion.
    await _storage.wipe();
    // Whatever raced the logout call is ended too.
    _endSession();
    _logger.info('signed out${allDevices ? ' on all devices' : ''}');
    _events.add(SessionEvent.signedOut);
  }

  @override
  void applyServerState({
    bool? hasAcceptedCurrentDisclosures,
    bool? isRealMoneyEligible,
    bool? isPro,
  }) {
    // A late answer for a session that has ended must not set flags.
    if (!isAuthenticated) return;
    _hasAcceptedCurrentDisclosures =
        hasAcceptedCurrentDisclosures ?? _hasAcceptedCurrentDisclosures;
    _isRealMoneyEligible = isRealMoneyEligible ?? _isRealMoneyEligible;
    _isPro = isPro ?? _isPro;
  }

  Future<bool> _refresh() async {
    final generation = _generation;
    final refresh = _refreshToken;
    if (refresh == null) return false;
    final AuthTokens tokens;
    try {
      tokens = await _tokenApi.refresh(refresh);
    } on Object catch (error) {
      if (generation != _generation) return false;
      if (_isRejection(error)) {
        await _expire();
        return false;
      }
      // Offline, timeout, 5xx: keep the session and try again later.
      _logger.warning('token refresh failed: ${error.runtimeType}');
      return false;
    }
    if (generation != _generation) return false;
    _setTokens(tokens);
    try {
      await _persist(tokens);
    } on Object catch (error) {
      // The new tokens still work for this run. After a restart the old
      // refresh token is rejected and the user signs in again.
      _logger.warning('refreshed tokens not saved: ${error.runtimeType}');
    }
    if (generation != _generation) {
      // The session ended while these were being saved, and its wipe may
      // have run first. Nothing may outlive the session, so take them out.
      await _deleteTokens();
      return false;
    }
    _logger.info('tokens refreshed');
    return true;
  }

  static bool _isRejection(Object error) =>
      error is UnauthorizedException ||
      (error is ServerException && error.statusCode == 403);

  Future<void> _expire() async {
    _endSession();
    await _storage.wipe();
    _logger.info('session expired');
    _events.add(SessionEvent.expired);
  }

  /// Ends the session in memory at once. A refresh still in flight sees the
  /// new generation and drops its tokens.
  void _endSession() {
    _generation++;
    _refreshing = null;
    _clearMemory();
  }

  void _setTokens(AuthTokens tokens) {
    _accessToken = tokens.accessToken;
    _refreshToken = tokens.refreshToken;
    _expiresAt = tokens.accessTokenExpiresAt.toUtc();
  }

  void _clearMemory() {
    _accessToken = null;
    _refreshToken = null;
    _expiresAt = null;
    _hasAcceptedCurrentDisclosures = false;
    _isRealMoneyEligible = false;
    _isPro = false;
  }

  Future<void> _persist(AuthTokens tokens) async {
    await _storage.write(SecureKey.accessToken, tokens.accessToken);
    await _storage.write(SecureKey.refreshToken, tokens.refreshToken);
    await _storage.write(
      SecureKey.accessTokenExpiresAt,
      tokens.accessTokenExpiresAt.toUtc().toIso8601String(),
    );
  }

  Future<void> _deleteTokens() async {
    for (final key in const <SecureKey>[
      SecureKey.accessToken,
      SecureKey.refreshToken,
      SecureKey.accessTokenExpiresAt,
    ]) {
      try {
        await _storage.delete(key);
      } on Object catch (error) {
        _logger.warning(
          'stale session key not deleted (${error.runtimeType}) for '
          '${key.name}',
        );
      }
    }
  }

  Future<String?> _read(SecureKey key) async {
    try {
      return await _storage.read(key);
    } on Object {
      // read() never throws by contract; unreadable means missing.
      return null;
    }
  }
}

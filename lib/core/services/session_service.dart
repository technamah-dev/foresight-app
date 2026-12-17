/// What the route middlewares need to know about the current user.
/// The server decides every value; the app only mirrors its last answer.
abstract interface class SessionService {
  bool get isAuthenticated;

  /// Age and risk disclosures accepted for the current legal version.
  bool get hasAcceptedCurrentDisclosures;

  /// Server-side eligibility for real-money trading. False until the server
  /// says otherwise.
  bool get isRealMoneyEligible;

  bool get isPro;
}

/// Nobody is signed in. Used by tests and as a safe fallback.
final class SignedOutSessionService implements SessionService {
  const SignedOutSessionService();

  @override
  bool get isAuthenticated => false;

  @override
  bool get hasAcceptedCurrentDisclosures => false;

  @override
  bool get isRealMoneyEligible => false;

  @override
  bool get isPro => false;
}

/// Tokens returned by POST /auth/otp/verify, /auth/social and /auth/refresh:
/// `{"accessToken": "...", "refreshToken": "...", "expiresIn": 900}`.
/// [toString] never prints a token.
final class AuthTokens {
  const AuthTokens({
    required this.accessToken,
    required this.refreshToken,
    required this.accessTokenExpiresAt,
  });

  /// Throws [FormatException] when a field is missing or has the wrong type.
  factory AuthTokens.fromJson(
    Map<String, Object?> json, {
    required DateTime receivedAt,
  }) {
    final access = json['accessToken'];
    final refresh = json['refreshToken'];
    final expiresIn = json['expiresIn'];
    if (access is! String || access.isEmpty) {
      throw const FormatException('accessToken');
    }
    if (refresh is! String || refresh.isEmpty) {
      throw const FormatException('refreshToken');
    }
    if (expiresIn is! int || expiresIn <= 0) {
      throw const FormatException('expiresIn');
    }
    return AuthTokens(
      accessToken: access,
      refreshToken: refresh,
      accessTokenExpiresAt: receivedAt.toUtc().add(
        Duration(seconds: expiresIn),
      ),
    );
  }

  final String accessToken;

  /// Single use: the server rotates it on every refresh.
  final String refreshToken;

  /// UTC.
  final DateTime accessTokenExpiresAt;

  @override
  String toString() => 'AuthTokens(<redacted>)';
}

/// What the API client's auth interceptor needs from the session.
abstract interface class TokenProvider {
  /// Changes on a session boundary, never on an ordinary token refresh.
  int get sessionGeneration;

  /// The current access token, or null when signed out. Never log it.
  String? get accessToken;

  /// True when signed in and the access token is missing or expires within
  /// [leeway].
  bool accessTokenExpiresWithin(Duration leeway);

  /// Exchanges the refresh token for new tokens. Single-flight: concurrent
  /// callers share one POST /auth/refresh. Returns true when a new access
  /// token is available. When the server rejects the refresh token (401 or
  /// 403), the session is wiped, [SessionEvent.expired] is emitted and it
  /// returns false. Never throws.
  Future<bool> refreshTokens();
}

enum SessionEvent { signedIn, signedOut, expired }

/// The real session: tokens in secure storage, server-decided flags in memory.
abstract interface class SessionManager
    implements SessionService, TokenProvider {
  /// Loads tokens from secure storage. Call once at startup, before runApp.
  /// Never throws; unreadable storage means signed out.
  Future<void> restore();

  /// Persists tokens after sign-in (Sprint 2) and emits
  /// [SessionEvent.signedIn].
  Future<void> signIn(AuthTokens tokens);

  /// Calls POST /auth/logout (or /auth/logout-all) best-effort, then always
  /// wipes secure storage and in-memory state and emits
  /// [SessionEvent.signedOut]. Never throws.
  Future<void> signOut({bool allDevices = false});

  /// Mirrors the server's latest answers (GET /me, eligibility check).
  /// A null argument leaves that value unchanged. Reset on sign-out.
  void applyServerState({
    bool? hasAcceptedCurrentDisclosures,
    bool? isRealMoneyEligible,
    bool? isPro,
  });

  /// Broadcast stream.
  Stream<SessionEvent> get events;
}

/// The token endpoints. Implementations call them without the auth
/// interceptor and throw only `AppException`.
abstract interface class AuthTokenApi {
  /// POST /auth/refresh with `{"refreshToken": ...}`.
  Future<AuthTokens> refresh(String refreshToken);

  /// POST /auth/logout, or /auth/logout-all when [allDevices], with
  /// `{"refreshToken": ...}`.
  Future<void> logout({required String refreshToken, required bool allDevices});
}

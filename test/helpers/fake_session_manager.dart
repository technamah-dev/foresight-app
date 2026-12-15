import 'dart:async';

import 'package:foresight/core/services/session_service.dart';

import 'fake_session_service.dart';

/// A [SessionManager] for tests: settable tokens and flags, counted calls and
/// a configurable [refreshResult]. A successful refresh installs
/// [refreshedAccessToken]. Signed in means [accessToken] or [isAuthenticated]
/// was set.
class FakeSessionManager extends FakeSessionService implements SessionManager {
  FakeSessionManager({
    super.isAuthenticated,
    super.hasAcceptedCurrentDisclosures,
    super.isRealMoneyEligible,
    super.isPro,
    this.accessToken,
    this.expiresSoon = false,
    this.refreshResult = true,
    this.refreshedAccessToken = 'refreshed-access-token',
  });

  @override
  String? accessToken;

  @override
  int sessionGeneration = 0;

  /// Answer of [accessTokenExpiresWithin], whatever the leeway.
  bool expiresSoon;

  bool refreshResult;
  String refreshedAccessToken;

  /// When set, [refreshTokens] waits for it before answering.
  Completer<void>? refreshGate;

  int restoreCalls = 0;
  int refreshCalls = 0;
  final List<AuthTokens> signIns = <AuthTokens>[];
  final List<bool> signOuts = <bool>[];

  final StreamController<SessionEvent> controller =
      StreamController<SessionEvent>.broadcast();

  @override
  Stream<SessionEvent> get events => controller.stream;

  @override
  bool accessTokenExpiresWithin(Duration leeway) =>
      isAuthenticated && expiresSoon;

  @override
  Future<void> restore() async => restoreCalls++;

  @override
  Future<bool> refreshTokens() async {
    refreshCalls++;
    await refreshGate?.future;
    if (refreshResult) {
      accessToken = refreshedAccessToken;
      expiresSoon = false;
    }
    return refreshResult;
  }

  @override
  Future<void> signIn(AuthTokens tokens) async {
    sessionGeneration++;
    signIns.add(tokens);
    accessToken = tokens.accessToken;
    isAuthenticated = true;
    controller.add(SessionEvent.signedIn);
  }

  @override
  Future<void> signOut({bool allDevices = false}) async {
    sessionGeneration++;
    signOuts.add(allDevices);
    accessToken = null;
    isAuthenticated = false;
    hasAcceptedCurrentDisclosures = false;
    isRealMoneyEligible = false;
    isPro = false;
    controller.add(SessionEvent.signedOut);
  }

  @override
  void applyServerState({
    bool? hasAcceptedCurrentDisclosures,
    bool? isRealMoneyEligible,
    bool? isPro,
  }) {
    this.hasAcceptedCurrentDisclosures =
        hasAcceptedCurrentDisclosures ?? this.hasAcceptedCurrentDisclosures;
    this.isRealMoneyEligible = isRealMoneyEligible ?? this.isRealMoneyEligible;
    this.isPro = isPro ?? this.isPro;
  }

  /// Sends [event] on [events], as the real session does.
  void emit(SessionEvent event) => controller.add(event);

  Future<void> close() => controller.close();
}

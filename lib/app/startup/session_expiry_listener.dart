import 'dart:async';

import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/core/services/session_service.dart';

/// Sends the user to Welcome when the session expires (the refresh token was
/// rejected), wherever they are. A sign-out the user asked for is handled by
/// the screen that asked.
final class SessionExpiryListener {
  SessionExpiryListener({required this._session, required this._navigation});

  final SessionManager _session;
  final NavigationService _navigation;

  StreamSubscription<SessionEvent>? _subscription;

  /// Starts listening. A second call does nothing.
  void start() {
    _subscription ??= _session.events.listen((event) {
      if (event == SessionEvent.expired) {
        unawaited(_navigation.offAllNamed(Routes.welcome));
      }
    });
  }

  /// Stops listening. [start] may be called again afterwards.
  void dispose() {
    unawaited(_subscription?.cancel());
    _subscription = null;
  }
}

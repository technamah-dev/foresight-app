import 'dart:async';

/// Whether our backend can be reached, judged only from how API requests end
/// (Sprint 18 spec T0). No connectivity package and no extra traffic: a
/// connection error marks it unreachable, and any answer from the server,
/// even an error status, marks it reachable again.
final class ConnectionMonitor {
  final StreamController<bool> _changes = StreamController<bool>.broadcast(
    sync: true,
  );
  bool _offline = false;

  /// The last request could not reach the backend.
  bool get offline => _offline;

  /// Each change of [offline].
  Stream<bool> get changes => _changes.stream;

  /// The server answered.
  void reportReachable() => _set(offline: false);

  /// The request failed before any answer: no connection, or the TLS
  /// handshake broke off.
  void reportUnreachable() => _set(offline: true);

  void _set({required bool offline}) {
    if (_offline == offline || _changes.isClosed) return;
    _offline = offline;
    _changes.add(offline);
  }

  Future<void> close() => _changes.close();
}

import 'dart:async';

import 'package:foresight/core/network/connection_monitor.dart';
import 'package:foresight/core/utils/foreground_timer.dart';
import 'package:foresight/data/repositories/config_repository.dart';
import 'package:get/get.dart';

/// Drives the app-wide offline banner (Sprint 18 spec T1). While the backend
/// is unreachable it reads `GET /config` again every [checkInterval] in the
/// foreground, so the banner clears even on a screen that makes no requests.
/// The answer reaches [ConnectionMonitor] through the API client.
class OfflineBannerViewModel extends GetxController {
  OfflineBannerViewModel({
    required this._connection,
    required this._config,
    this._checkInterval = checkInterval,
  });

  static const checkInterval = Duration(seconds: 15);

  final ConnectionMonitor _connection;
  final ConfigRepository _config;
  final Duration _checkInterval;

  /// The banner shows.
  final RxBool offline = false.obs;

  /// A check is on its way; Try again waits.
  final RxBool checking = false.obs;

  StreamSubscription<bool>? _changes;
  ForegroundTimer? _timer;
  var _closed = false;

  @override
  void onInit() {
    super.onInit();
    _changes = _connection.changes.listen(_apply);
    _apply(_connection.offline);
  }

  void _apply(bool value) {
    offline.value = value;
    if (value) {
      _timer ??= ForegroundTimer(_checkInterval, () => unawaited(check()));
    } else {
      _timer?.cancel();
      _timer = null;
    }
  }

  /// Asks the backend once. Nothing happens while online or mid-check.
  Future<void> check() async {
    if (_closed || checking.value || !offline.value) return;
    checking.value = true;
    try {
      await _config.load(refresh: true);
    } finally {
      if (!_closed) checking.value = false;
    }
  }

  @override
  void onClose() {
    _closed = true;
    unawaited(_changes?.cancel());
    _timer?.cancel();
    _timer = null;
    super.onClose();
  }
}

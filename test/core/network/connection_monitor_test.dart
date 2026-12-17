import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/network/connection_monitor.dart';

void main() {
  test('starts online and reports each change once', () async {
    final monitor = ConnectionMonitor();
    final changes = <bool>[];
    monitor.changes.listen(changes.add);

    expect(monitor.offline, isFalse);
    monitor
      ..reportReachable()
      ..reportUnreachable()
      ..reportUnreachable()
      ..reportReachable();

    expect(changes, <bool>[true, false]);
    expect(monitor.offline, isFalse);
    await monitor.close();
  });

  test('reports nothing after close', () async {
    final monitor = ConnectionMonitor();
    await monitor.close();
    monitor.reportUnreachable();

    expect(monitor.offline, isFalse);
  });
}

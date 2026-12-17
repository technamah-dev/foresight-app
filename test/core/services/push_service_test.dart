import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/services/push_service.dart';

void main() {
  test('an alert notification names its market', () {
    expect(
      alertTicker(<String, Object?>{
        'type': 'alert',
        'ticker': 'SAMPLE-CPI-27JAN',
      }),
      'SAMPLE-CPI-27JAN',
    );
  });

  test('anything else names no market', () {
    for (final data in <Map<String, Object?>>[
      <String, Object?>{},
      <String, Object?>{'type': 'promo', 'ticker': 'SAMPLE-CPI-27JAN'},
      <String, Object?>{'type': 'alert'},
      <String, Object?>{'type': 'alert', 'ticker': 42},
      <String, Object?>{'type': 'alert', 'ticker': '../me'},
      <String, Object?>{'type': 'alert', 'ticker': 'sample-lowercase'},
    ]) {
      expect(alertTicker(data), isNull, reason: '$data');
    }
  });

  test(
    'without a provider: never allowed, no token, no notifications',
    () async {
      const push = UnavailablePushService();

      expect(await push.hasPermission(), isFalse);
      expect(await push.requestPermission(), isFalse);
      expect(await push.token(), isNull);
      expect(await push.tokenRefreshes.isEmpty, isTrue);
      expect(await push.openedTickers.isEmpty, isTrue);
      expect(await push.receivedTickers.isEmpty, isTrue);
    },
  );
}

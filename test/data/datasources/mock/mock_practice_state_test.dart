import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/data/datasources/mock/fixture_loader.dart';
import 'package:foresight/data/datasources/mock/mock_market_prices.dart';
import 'package:foresight/data/datasources/mock/mock_practice_state.dart';
import 'package:foresight/data/datasources/mock/mock_rejection.dart';

import '../../../helpers/disk_asset_bundle.dart';

const _btc = 'SAMPLE-BTC-27JAN-100K';

Matcher _rejected(int status, String code) => throwsA(
  isA<MockRejection>()
      .having((r) => r.status, 'status', status)
      .having((r) => r.code, 'code', code),
);

/// The request checks the end-to-end flow test can't reach, because the
/// app's data sources never send these.
void main() {
  late MockPracticeState state;

  setUp(() {
    final fixtures = FixtureLoader(bundle: DiskAssetBundle());
    state = MockPracticeState(
      fixtures: fixtures,
      prices: MockMarketPrices(fixtures),
      now: () => DateTime.utc(2026, 12, 17),
    );
  });

  test('a malformed order is invalid', () async {
    for (final request in <Object?>[
      null,
      'order',
      <String, Object?>{'ticker': _btc, 'side': 'maybe', 'amount': '10.00'},
      <String, Object?>{'ticker': _btc, 'side': 'yes', 'amount': 10},
      <String, Object?>{'ticker': _btc, 'side': 'yes', 'amount': 'ten'},
      <String, Object?>{'side': 'yes', 'amount': '10.00'},
    ]) {
      await expectLater(
        state.placeOrder(request, null),
        _rejected(400, 'invalid_order'),
        reason: '$request',
      );
    }
  });

  test('an order for an unknown market is not found', () async {
    await expectLater(
      state.placeOrder(<String, Object?>{
        'ticker': 'SAMPLE-NOPE',
        'side': 'yes',
        'amount': '10.00',
      }, null),
      _rejected(404, 'not_found'),
    );
  });

  test('an order without a key still fills, each time', () async {
    final order = <String, Object?>{
      'ticker': _btc,
      'side': 'yes',
      'amount': '2.90',
    };
    final first = await state.placeOrder(order, null);
    final second = await state.placeOrder(order, null);
    expect(second['orderId'], isNot(first['orderId']));
    expect((await state.position(_btc))['contracts'], 20);
  });

  test('the settled sample position stays settled', () async {
    final settled = await state.position('SAMPLE-GDP-26Q3');
    expect(settled['status'], 'settled');
    expect(settled['payout'], '50.00');
    await expectLater(state.position(_btc), _rejected(404, 'not_found'));
  });

  test('a malformed alert is invalid', () async {
    await expectLater(state.createAlert(null), _rejected(400, 'invalid_alert'));
    await expectLater(
      state.createAlert(<String, Object?>{'ticker': _btc}),
      _rejected(400, 'invalid_alert'),
    );
  });

  test('a reminder that is not offered is invalid', () async {
    await expectLater(
      state.setLimits(<String, Object?>{'sessionReminderMinutes': 7}),
      _rejected(400, 'invalid_reminder'),
    );
    expect((await state.limits())['sessionReminderMinutes'], isNull);
    // No body turns reminders off.
    await state.setLimits(<String, Object?>{'sessionReminderMinutes': 15});
    await state.setLimits(null);
    expect((await state.limits())['sessionReminderMinutes'], isNull);
  });

  test('a rejection names its status and code', () {
    expect(
      const MockRejection.notFound().toString(),
      'MockRejection(404, not_found)',
    );
  });
}

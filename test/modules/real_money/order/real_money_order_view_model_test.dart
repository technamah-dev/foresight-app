import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/security/biometric_service.dart';
import 'package:foresight/core/security/rasp_service.dart';
import 'package:foresight/core/utils/idempotency.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/real_money.dart';
import 'package:foresight/domain/real_money_gate.dart';
import 'package:foresight/modules/real_money/order/real_money_order_view_model.dart';

import '../../../app/widgets/market_test_data.dart';
import '../../../helpers/fake_biometric_service.dart';
import '../../../helpers/fake_dialog_service.dart';
import '../../../helpers/fake_market_repository.dart';
import '../../../helpers/fake_rasp_service.dart';
import '../../../helpers/fake_real_money_repository.dart';
import '../../../helpers/real_money_gate.dart';

const _ticker = 'SAMPLE-IDX-27JAN13';

/// Holds the step-up prompt until [answer] completes.
class _HeldBiometrics implements BiometricService {
  final Completer<BiometricResult> answer = Completer<BiometricResult>();

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<BiometricResult> authenticate(BiometricReason reason) => answer.future;
}

void main() {
  late FakeMarketRepository markets;
  late FakeRealMoneyRepository money;
  late FakeBiometricService biometrics;
  late FakeDialogService dialog;

  setUp(() {
    markets = FakeMarketRepository()
      ..onDetail = ((_) =>
          Ok<MarketDetail>(MarketDetail(market: sampleMarket())));
    money = FakeRealMoneyRepository();
    biometrics = FakeBiometricService();
    dialog = FakeDialogService();
  });

  RealMoneyOrderViewModel make({
    String? ticker = _ticker,
    MarketSide side = MarketSide.yes,
    RealMoneyGate? gate,
    BiometricService? stepUp,
  }) => RealMoneyOrderViewModel(
    ticker: ticker,
    side: side,
    markets: markets,
    money: money,
    gate: gate ?? realMoneyGate(),
    biometrics: stepUp ?? biometrics,
    dialog: dialog,
  );

  Future<RealMoneyOrderViewModel> ready({
    MarketSide side = MarketSide.yes,
    RealMoneyGate? gate,
    BiometricService? stepUp,
  }) async {
    final viewModel = make(side: side, gate: gate, stepUp: stepUp)..onReady();
    await pumpEventQueue();
    return viewModel;
  }

  group('the market', () {
    test('opening it loads the market', () async {
      final viewModel = await ready();

      expect(markets.detailCalls.map((call) => call.$1), <String>[_ticker]);
      expect(viewModel.market.value, isA<ViewData<MarketDetail>>());
      expect(viewModel.marketClosed, isFalse);
      expect(viewModel.canPlace, isTrue);
    });

    test('a ticker that failed the check is not found, with nothing sent', () {
      final viewModel = make(ticker: null)..onReady();

      expect(markets.detailCalls, isEmpty);
      expect(
        viewModel.market.value,
        isA<ViewFailure<MarketDetail>>().having(
          (state) => state.failure,
          'failure',
          isA<NotFoundFailure>(),
        ),
      );
      expect(viewModel.canPlace, isFalse);
    });

    test('a failed load shows it; trying again loads again', () async {
      markets.onDetail = (_) => const Err<MarketDetail>(NetworkFailure());
      final viewModel = await ready();

      expect(viewModel.market.value, isA<ViewFailure<MarketDetail>>());

      markets.onDetail = (_) =>
          Ok<MarketDetail>(MarketDetail(market: sampleMarket()));
      await viewModel.load();

      expect(viewModel.market.value, isA<ViewData<MarketDetail>>());
    });

    test('a closed market takes no order', () async {
      markets.onDetail = (_) => Ok<MarketDetail>(
        MarketDetail(market: sampleMarket(status: MarketStatus.closed)),
      );
      final viewModel = await ready();

      await viewModel.placeOrder();

      expect(viewModel.marketClosed, isTrue);
      expect(viewModel.canPlace, isFalse);
      expect(biometrics.reasons, isEmpty);
      expect(money.orders, isEmpty);
    });

    test(
      'only the latest load counts, and a closed screen applies none',
      () async {
        markets.holdDetail = true;
        final viewModel = make();

        final stale = viewModel.load();
        final latest = viewModel.load();
        markets.heldDetails.last.complete(
          Ok<MarketDetail>(MarketDetail(market: sampleMarket())),
        );
        await latest;
        markets.heldDetails.first.complete(
          const Err<MarketDetail>(NetworkFailure()),
        );
        await stale;

        expect(viewModel.market.value, isA<ViewData<MarketDetail>>());

        final late = viewModel.load();
        viewModel.onClose();
        markets.heldDetails.last.complete(
          const Err<MarketDetail>(NetworkFailure()),
        );
        await late;

        expect(viewModel.market.value, isA<ViewLoading<MarketDetail>>());
      },
    );

    test('closed before it is ready, it loads nothing', () {
      make()
        ..onClose()
        ..onReady();

      expect(markets.detailCalls, isEmpty);
    });
  });

  group('the order', () {
    test('starts at one contract on the side it was opened with', () {
      final viewModel = make(side: MarketSide.no);

      expect(viewModel.side.value, MarketSide.no);
      expect(viewModel.contracts.value, 1);
      expect(viewModel.canRemove, isFalse);
      expect(viewModel.canAdd, isTrue);
    });

    test('contracts stay between the bounds', () {
      final viewModel = make()..removeContract();

      expect(viewModel.contracts.value, RealMoneyOrder.minContracts);

      viewModel
        ..addContract()
        ..addContract();
      expect(viewModel.contracts.value, 3);

      viewModel.contracts.value = RealMoneyOrder.maxContracts;
      viewModel.addContract();
      expect(viewModel.contracts.value, RealMoneyOrder.maxContracts);
      expect(viewModel.canAdd, isFalse);
    });

    test('the side changes; the same side changes nothing', () {
      final viewModel = make()..selectSide(MarketSide.no);

      expect(viewModel.side.value, MarketSide.no);

      viewModel.selectSide(MarketSide.no);
      expect(viewModel.side.value, MarketSide.no);
    });
  });

  group('Place order', () {
    test('asks for the step-up, then sends the order to the stub, which says '
        "real-money trading isn't available yet", () async {
      final viewModel = await ready(side: MarketSide.no);
      viewModel.addContract();

      await viewModel.placeOrder();

      expect(biometrics.reasons, <BiometricReason>[
        BiometricReason.sensitiveAction,
      ]);
      final sent = money.orders.single;
      expect(sent.order.ticker, _ticker);
      expect(sent.order.side, MarketSide.no);
      expect(sent.order.contracts, 2);
      expect(IdempotencyKeys.isValid(sent.idempotencyKey), isTrue);
      expect(dialog.messages, <String>['real_money.not_available']);
      expect(viewModel.submitting.value, isFalse);
    });

    test('sending the same order again reuses its key; a change is a new '
        'order', () async {
      final viewModel = await ready();

      await viewModel.placeOrder();
      await viewModel.placeOrder();
      viewModel.addContract();
      await viewModel.placeOrder();
      viewModel.selectSide(MarketSide.no);
      await viewModel.placeOrder();

      final keys = [for (final sent in money.orders) sent.idempotencyKey];
      expect(keys[1], keys[0]);
      expect(keys.toSet(), hasLength(3));
    });

    test('an order Kalshi accepts frees its key', () async {
      money.result = const Ok<void>(null);
      final viewModel = await ready();

      await viewModel.placeOrder();
      await viewModel.placeOrder();

      expect(dialog.messages, isEmpty);
      expect(
        money.orders[1].idempotencyKey,
        isNot(money.orders[0].idempotencyKey),
      );
    });

    test('closed real money asks for nothing and sends nothing', () async {
      final viewModel = await ready(gate: realMoneyGate(flag: false));

      await viewModel.placeOrder();

      expect(biometrics.reasons, isEmpty);
      expect(money.orders, isEmpty);
      expect(dialog.messages, <String>['real_money.not_available']);
    });

    test('a compromised device asks for nothing and sends nothing', () async {
      final viewModel = await ready(
        gate: realMoneyGate(
          rasp: FakeRaspService(
            detected: <SecuritySignal>{SecuritySignal.hooks},
          ),
        ),
      );

      await viewModel.placeOrder();

      expect(biometrics.reasons, isEmpty);
      expect(money.orders, isEmpty);
      expect(dialog.messages, <String>['real_money.blocked']);
    });

    for (final (result, message) in <(BiometricResult, String?)>[
      (BiometricResult.cancelled, null),
      (BiometricResult.unavailable, 'real_money.order.needs_lock'),
      (BiometricResult.lockedOut, 'app_lock.locked_out'),
      (BiometricResult.failed, 'app_lock.failed'),
    ]) {
      test('a step-up that ends ${result.name} sends nothing', () async {
        biometrics = FakeBiometricService(fallbackResult: result);
        final viewModel = await ready();

        await viewModel.placeOrder();

        expect(money.orders, isEmpty);
        expect(dialog.messages, <String>[?message]);
        expect(viewModel.submitting.value, isFalse);
      });
    }

    test(
      'while the step-up runs, nothing changes and nothing more is sent',
      () async {
        final held = _HeldBiometrics();
        final viewModel = await ready(stepUp: held);

        final placing = viewModel.placeOrder();
        viewModel
          ..addContract()
          ..selectSide(MarketSide.no);
        await viewModel.placeOrder();

        expect(viewModel.submitting.value, isTrue);
        expect(viewModel.canPlace, isFalse);
        expect(viewModel.contracts.value, 1);
        expect(viewModel.side.value, MarketSide.yes);

        held.answer.complete(BiometricResult.success);
        await placing;

        expect(money.orders, hasLength(1));
      },
    );

    test('a compromise during the step-up blocks the order', () async {
      final held = _HeldBiometrics();
      final rasp = FakeRaspService();
      final vm = await ready(
        stepUp: held,
        gate: realMoneyGate(rasp: rasp),
      );
      final sending = vm.placeOrder();
      rasp.emit(SecuritySignal.hooks);
      held.answer.complete(BiometricResult.success);
      await sending;
      expect(money.orders, isEmpty);
      expect(vm.submitting.value, isFalse);
      expect(dialog.messages, ['real_money.blocked']);
      await rasp.close();
    });

    test('closed during the step-up, it sends nothing', () async {
      final held = _HeldBiometrics();
      final viewModel = await ready(stepUp: held);

      final placing = viewModel.placeOrder();
      viewModel.onClose();
      held.answer.complete(BiometricResult.success);
      await placing;

      expect(money.orders, isEmpty);
      expect(dialog.messages, isEmpty);
    });

    test('closed while the order is out, it shows nothing', () async {
      money.hold = Completer<void>();
      final viewModel = await ready();

      final placing = viewModel.placeOrder();
      await pumpEventQueue();
      viewModel.onClose();
      money.hold!.complete();
      await placing;

      expect(money.orders, hasLength(1));
      expect(dialog.messages, isEmpty);
    });
  });
}

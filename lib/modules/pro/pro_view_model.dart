import 'dart:async';

import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/security/rasp_service.dart';
import 'package:foresight/core/services/analytics_service.dart';
import 'package:foresight/core/services/dialog_service.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/core/services/purchases_service.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:foresight/core/utils/foreground_timer.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/account.dart';
import 'package:foresight/data/repositories/account_repository.dart';
import 'package:foresight/data/repositories/config_repository.dart';
import 'package:foresight/modules/pro/paywall_source.dart';
import 'package:get/get.dart';

/// What the paywall shows.
sealed class Paywall {
  const Paywall();
}

/// The user has Pro: no buy buttons.
final class ProOn extends Paywall {
  const ProOn();
}

/// The store's packages for the `/config` products, and the terms.
final class ProOffer extends Paywall {
  const ProOffer({required this.packages, required this.terms});

  final List<ProPackage> packages;
  final String terms;
}

/// The Pro paywall (Sprint 5 spec §4). The store takes the purchase; Pro is
/// on only when the server's `/me` says so, read again after a purchase or a
/// restore. No store, no listed product or no terms: Pro isn't available.
class ProViewModel extends GetxController {
  ProViewModel({
    required this.source,
    required this._account,
    required this._config,
    required this._purchases,
    required this._rasp,
    required this._session,
    required this._navigation,
    required this._dialog,
    required this._analytics,
    this._wait = _delay,
  });

  /// Where the paywall was opened from; null when the route did not say.
  final PaywallSource? source;
  final AccountRepository _account;
  final ConfigRepository _config;
  final PurchasesService _purchases;
  final RaspService _rasp;
  StreamSubscription<SecuritySignal>? _signals;

  bool _blocked() {
    if (!_rasp.isCompromised) return false;
    _generation++;
    selected.value = null;
    state.value = const ViewFailure<Paywall>(IntegrityFailure());
    return true;
  }

  final SessionManager _session;
  final NavigationService _navigation;
  final DialogService _dialog;
  final AnalyticsService _analytics;
  final Future<void> Function(Duration) _wait;

  /// After a purchase or a restore, `/me` is read this many times, [gap]
  /// apart, before the paywall says the purchase is being confirmed.
  static const reads = 3;
  static const gap = Duration(seconds: 2);

  static Future<void> _delay(Duration duration) =>
      Future<void>.delayed(duration);

  /// The plan's name, for the view.
  static String planKey(ProPlan plan) => switch (plan) {
    ProPlan.monthly => 'pro.monthly',
    ProPlan.yearly => 'pro.yearly',
  };

  final Rx<ViewState<Paywall>> state = Rx<ViewState<Paywall>>(
    const ViewLoading<Paywall>(),
  );

  /// The package Subscribe buys.
  final Rx<ProPackage?> selected = Rx<ProPackage?>(null);

  /// A purchase or a restore on its way, until `/me` has been read.
  final RxBool busy = false.obs;

  Completer<void>? _resume;
  var _closed = false;
  var _generation = 0;

  @override
  void onReady() {
    super.onReady();
    if (_closed) return;
    _signals = _rasp.signals.listen((_) => _blocked());
    if (source case final source?) {
      _analytics.track(PaywallViewed(source: source.wire));
    }
    unawaited(load());
  }

  @override
  void onClose() {
    _closed = true;
    if (_resume case final pending? when !pending.isCompleted) {
      pending.complete();
    }
    unawaited(_signals?.cancel());
    super.onClose();
  }

  Future<void> load() async {
    if (_closed || _blocked()) return;
    selected.value = null;
    final generation = ++_generation;
    bool stale() => _closed || generation != _generation;
    state.value = const ViewLoading<Paywall>();

    final Account account;
    switch (await _account.me()) {
      case Ok(:final value):
        account = value;
      case Err(:final failure):
        if (!stale()) state.value = ViewFailure<Paywall>(failure);
        return;
    }
    if (stale()) return;
    _session.applyServerState(isPro: account.isPro);
    if (account.isPro) {
      state.value = const ViewData<Paywall>(ProOn());
      return;
    }

    final String? terms;
    final Set<String> products;
    switch (await _config.load()) {
      case Ok(:final value):
        terms = value.disclosures.subscriptionTerms?.trim();
        products = value.proProductIds.toSet();
      case Err(:final failure):
        if (!stale()) state.value = ViewFailure<Paywall>(failure);
        return;
    }
    if (stale() || _blocked() || !_session.isAuthenticated) return;
    await _purchases.identify(account.id);
    if (stale() || _blocked() || !_session.isAuthenticated) return;
    final packages = <ProPackage>[
      for (final package in await _purchases.packages())
        if (products.contains(package.productId)) package,
    ];
    if (stale()) return;
    if (terms == null || terms.isEmpty || packages.isEmpty) {
      state.value = const ViewEmpty<Paywall>();
      return;
    }
    selected.value = packages.first;
    state.value = ViewData<Paywall>(ProOffer(packages: packages, terms: terms));
  }

  void select(ProPackage? package) {
    if (package != null) selected.value = package;
  }

  /// Buys the selected package. A cancelled purchase changes nothing.
  Future<void> subscribe() async {
    final package = selected.value;
    if (_closed ||
        package == null ||
        busy.value ||
        _blocked() ||
        !_session.isAuthenticated) {
      return;
    }
    busy.value = true;
    final outcome = await _purchases.buy(package);
    if (_closed) return;
    switch (outcome) {
      case PurchaseOutcome.completed:
        _analytics.track(ProPurchased(plan: package.plan.wire));
        await _confirm();
      case PurchaseOutcome.cancelled:
        busy.value = false;
      case PurchaseOutcome.failed:
        busy.value = false;
        _dialog.showMessage('pro.purchase_failed');
    }
  }

  Future<void> restore() async {
    if (_closed || busy.value || _blocked() || !_session.isAuthenticated) {
      return;
    }
    busy.value = true;
    final outcome = await _purchases.restore();
    if (_closed) return;
    switch (outcome) {
      case PurchaseOutcome.completed:
        await _confirm();
      case PurchaseOutcome.cancelled:
        busy.value = false;
      case PurchaseOutcome.failed:
        busy.value = false;
        _dialog.showMessage('pro.restore_failed');
    }
  }

  /// Reads `/me` until it says Pro, at most [reads] times.
  Future<void> _confirm() async {
    for (var read = 0; read < reads; read++) {
      if (read > 0) await _wait(gap);
      // The store can return while the app is still in the background.
      while (!_closed && !inForeground) {
        final resume = _resume = Completer<void>();
        final listener = AppLifecycleListener(
          onResume: () {
            if (!resume.isCompleted) resume.complete();
          },
        );
        await resume.future;
        listener.dispose();
        _resume = null;
      }
      if (_closed) return;
      if (!_session.isAuthenticated || _blocked()) {
        busy.value = false;
        return;
      }
      final result = await _account.me(refresh: true);
      if (_closed) return;
      if (result case Ok(value: Account(isPro: true))) {
        _session.applyServerState(isPro: true);
        busy.value = false;
        state.value = const ViewData<Paywall>(ProOn());
        _dialog.showMessage('pro.welcome');
        _navigation.back();
        return;
      }
    }
    busy.value = false;
    _dialog.showMessage('pro.confirming');
  }
}

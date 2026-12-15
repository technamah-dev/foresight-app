import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/app/widgets/state_views.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/security/rasp_service.dart';
import 'package:foresight/core/services/analytics_service.dart';
import 'package:foresight/core/services/dialog_service.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/core/services/purchases_service.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/models/account.dart';
import 'package:foresight/data/repositories/account_repository.dart';
import 'package:foresight/data/repositories/config_repository.dart';
import 'package:foresight/modules/pro/paywall_source.dart';
import 'package:foresight/modules/pro/pro_binding.dart';
import 'package:foresight/modules/pro/pro_view.dart';
import 'package:foresight/modules/pro/pro_view_model.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/fake_dialog_service.dart';
import '../../helpers/fake_market_repository.dart';
import '../../helpers/fake_navigation_service.dart';
import '../../helpers/fake_purchases_service.dart';
import '../../helpers/fake_session_manager.dart';
import '../../helpers/recording_analytics_service.dart';
import '../../helpers/screen_harness.dart';
import 'pro_view_model_test.dart'
    show PaywallAccounts, proConfig, sampleAccount;

void main() {
  late PaywallAccounts account;
  late FakeConfigRepository config;
  late FakePurchasesService purchases;
  late FakeSessionManager session;
  late FakeNavigationService navigation;
  late FakeDialogService dialog;

  /// What each `/me` read after a purchase answers, in turn; then not Pro.
  late List<Result<Account>> reads;

  setUp(() {
    account = PaywallAccounts();
    reads = <Result<Account>>[];
    when(() => account.me())
        .thenAnswer((_) async => Ok<Account>(sampleAccount()));
    when(() => account.me(refresh: true)).thenAnswer(
      (_) async =>
          reads.isEmpty ? Ok<Account>(sampleAccount()) : reads.removeAt(0),
    );
    config = proConfig();
    purchases = FakePurchasesService();
    session = FakeSessionManager(isAuthenticated: true);
    navigation = FakeNavigationService();
    dialog = FakeDialogService();
  });

  tearDown(() async {
    Get.reset();
    await session.close();
  });

  Future<void> open(WidgetTester tester, {double textScale = 1}) async {
    Get.put<ProViewModel>(
      ProViewModel(
        source: PaywallSource.profile,
        account: account,
        config: config,
        rasp: const NoopRaspService(),
        purchases: purchases,
        session: session,
        navigation: navigation,
        dialog: dialog,
        analytics: RecordingAnalyticsService(),
      ),
    );
    await pumpScreen(tester, const ProView(), textScale: textScale);
    await tester.pump();
  }

  /// Scrolls until [finder] is wholly on screen, so a tap lands on it.
  Future<void> reveal(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(
      finder,
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(finder);
    await tester.pump();
  }

  testWidgets('what Pro adds, the plans, Subscribe, Restore and the terms', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await open(tester);

    expect(find.text('Foresight Pro'), findsOneWidget);
    expect(find.text('With Pro'), findsOneWidget);
    expect(
      find.text('AI briefs: why the odds moved, key dates and sources'),
      findsOneWidget,
    );
    expect(find.text('Custom alerts at a price you choose'), findsOneWidget);
    await reveal(tester, find.text('Store price B'));
    expect(find.text('Monthly'), findsOneWidget);
    expect(find.text('Store price A'), findsOneWidget);
    expect(find.text('Yearly'), findsOneWidget);
    await reveal(tester, find.text('Sample subscription terms'));
    expect(find.text('Subscribe'), findsOneWidget);
    expect(find.text('Restore purchases'), findsOneWidget);
    expect(find.text('Subscription terms'), findsOneWidget);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    handle.dispose();
  });

  testWidgets('Subscribe buys the plan picked; Pro on goes back', (
    tester,
  ) async {
    reads.add(Ok<Account>(sampleAccount(isPro: true)));
    await open(tester);

    await reveal(tester, find.text('Yearly'));
    await tester.tap(find.text('Yearly'));
    await reveal(tester, find.text('Subscribe'));
    await tester.tap(find.text('Subscribe'));
    await tester.pump();

    expect(purchases.calls, contains('buy yearly'));
    expect(dialog.messages, <String>['pro.welcome']);
    expect(navigation.calls.single.method, 'back');
    expect(find.text('Pro is on'), findsOneWidget);
  });

  testWidgets('still off: three reads two seconds apart, then confirming', (
    tester,
  ) async {
    await open(tester);

    await reveal(tester, find.text('Subscribe'));
    await tester.tap(find.text('Subscribe'));
    await tester.pump();
    expect(
      tester
          .widget<TextButton>(
            find.widgetWithText(TextButton, 'Restore purchases'),
          )
          .onPressed,
      isNull,
    );
    await tester.pump(ProViewModel.gap);
    await tester.pump(ProViewModel.gap);

    verify(() => account.me(refresh: true)).called(ProViewModel.reads);
    expect(dialog.messages, <String>['pro.confirming']);
  });

  testWidgets('Restore purchases asks the store', (tester) async {
    reads.add(Ok<Account>(sampleAccount(isPro: true)));
    await open(tester);

    await reveal(tester, find.text('Restore purchases'));
    await tester.tap(find.text('Restore purchases'));
    await tester.pump();

    expect(purchases.calls.last, 'restore');
    expect(dialog.messages, <String>['pro.welcome']);
  });

  testWidgets('with Pro: Pro is on, and nothing to buy', (tester) async {
    when(() => account.me())
        .thenAnswer((_) async => Ok<Account>(sampleAccount(isPro: true)));
    await open(tester);

    expect(find.text('Pro is on'), findsOneWidget);
    expect(find.text('Subscribe'), findsNothing);
    expect(find.text('Restore purchases'), findsNothing);
  });

  testWidgets("no store: Pro isn't available yet", (tester) async {
    purchases.offer = const <ProPackage>[];
    await open(tester);

    expect(find.text("Pro isn't available yet."), findsOneWidget);
    expect(find.text('Subscribe'), findsNothing);
  });

  testWidgets('a failure can be tried again', (tester) async {
    config.failure = const NetworkFailure();
    await open(tester);
    expect(find.byType(ErrorView), findsOneWidget);

    config.failure = null;
    await tester.tap(find.text('Try again'));
    await tester.pump();

    expect(find.text('Subscribe'), findsOneWidget);
  });

  testWidgets('at 200% text the terms can be reached', (tester) async {
    await open(tester, textScale: 2);

    await reveal(tester, find.text('Sample subscription terms'));

    expect(tester.takeException(), isNull);
  });

  void registerServices() {
    Get
      ..put<AccountRepository>(account)
      ..put<ConfigRepository>(config)
      ..put<RaspService>(const NoopRaspService())
      ..put<PurchasesService>(purchases)
      ..put<SessionManager>(session)
      ..put<NavigationService>(navigation)
      ..put<DialogService>(dialog)
      ..put<AnalyticsService>(RecordingAnalyticsService());
  }

  testWidgets('ProBinding: no source without a route argument', (tester) async {
    registerServices();
    ProBinding().dependencies();

    expect(Get.find<ProViewModel>().source, isNull);
  });

  testWidgets("the route's argument is where the paywall was opened from", (
    tester,
  ) async {
    registerServices();
    await tester.pumpWidget(
      GetMaterialApp(
        initialRoute: '/start',
        getPages: <GetPage<Object?>>[
          GetPage<Object?>(name: '/start', page: SizedBox.new),
          GetPage<Object?>(
            name: Routes.pro,
            page: ProView.new,
            binding: ProBinding(),
          ),
        ],
      ),
    );
    unawaited(
      Get.toNamed<Object?>(Routes.pro, arguments: PaywallSource.customAlert),
    );
    await tester.pumpAndSettle();

    expect(Get.find<ProViewModel>().source, PaywallSource.customAlert);
  });
}

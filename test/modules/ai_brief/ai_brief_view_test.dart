import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/formatters.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/app/widgets/state_views.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/services/analytics_service.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/models/ai_brief.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/repositories/ai_brief_repository.dart';
import 'package:foresight/data/repositories/market_repository.dart';
import 'package:foresight/modules/ai_brief/ai_brief_binding.dart';
import 'package:foresight/modules/ai_brief/ai_brief_view.dart';
import 'package:foresight/modules/ai_brief/ai_brief_view_model.dart';
import 'package:get/get.dart';

import '../../helpers/fake_engagement_repositories.dart';
import '../../helpers/fake_market_repository.dart';
import '../../helpers/fake_navigation_service.dart';
import '../../helpers/recording_analytics_service.dart';
import '../../helpers/screen_harness.dart';
import '../market_detail/market_detail_view_model_test.dart'
    show detail, ticker;
import 'ai_brief_view_model_test.dart' show sampleBrief;

/// Answers only when [answer] completes.
class _SlowBriefs extends FakeAiBriefRepository {
  final Completer<Result<AiBrief>> answer = Completer<Result<AiBrief>>();

  @override
  Future<Result<AiBrief>> brief(String ticker) => answer.future;
}

void main() {
  late FakeAiBriefRepository briefs;
  late FakeMarketRepository markets;

  setUp(() {
    briefs = FakeAiBriefRepository(Ok<AiBrief>(sampleBrief()));
    markets = FakeMarketRepository()
      ..onDetail = ((_) => Ok<MarketDetail>(detail()));
  });

  tearDown(Get.reset);

  Future<void> open(WidgetTester tester, {double textScale = 1}) async {
    Get.put<AiBriefViewModel>(
      AiBriefViewModel(
        ticker: ticker,
        briefs: briefs,
        markets: markets,
        navigation: FakeNavigationService(),
        analytics: RecordingAnalyticsService(),
      ),
    );
    await pumpScreen(tester, const AiBriefView(), textScale: textScale);
    await tester.pump();
  }

  testWidgets('the brief: why, key dates, sources and the disclaimer', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await open(tester);

    expect(find.text('AI brief'), findsOneWidget);
    expect(find.text('Will the sample index close above 100?'), findsOneWidget);
    expect(
      find.text(
        'Written ${Formatters.dateTime(DateTime.utc(2026, 12, 12, 10))}',
      ),
      findsOneWidget,
    );
    expect(find.text('Why the odds moved'), findsOneWidget);
    expect(find.text('The odds rose after the sample report.'), findsOneWidget);
    expect(find.text('Key dates'), findsOneWidget);
    expect(find.text('Sample report'), findsOneWidget);
    expect(find.text('Jan 15, 2027'), findsOneWidget);
    expect(find.text('Sources'), findsOneWidget);
    expect(find.text('Sample source'), findsOneWidget);
    expect(find.text('example.com'), findsOneWidget);
    expect(find.text('Not advice.'), findsOneWidget);
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });

  testWidgets('without key dates or sources, neither heading shows', (
    tester,
  ) async {
    briefs.result = Ok<AiBrief>(sampleBrief(bare: true));
    await open(tester);

    expect(find.text('Key dates'), findsNothing);
    expect(find.text('Sources'), findsNothing);
    expect(find.text('Not advice.'), findsOneWidget);
  });

  testWidgets('no brief yet', (tester) async {
    briefs.result = const Err<AiBrief>(NotFoundFailure());
    await open(tester);

    expect(find.text("There's no brief for this market yet."), findsOneWidget);
  });

  testWidgets('loading, then a failure that can be retried', (tester) async {
    final slow = _SlowBriefs();
    briefs = slow;
    await open(tester);
    expect(find.byType(LoadingView), findsOneWidget);

    slow.answer.complete(const Err<AiBrief>(NetworkFailure()));
    await tester.pump();
    expect(find.byType(ErrorView), findsOneWidget);

    await tester.tap(find.text('Try again'));
    await tester.pump();
    expect(find.byType(ErrorView), findsOneWidget);
  });

  testWidgets('fits at 200% text', (tester) async {
    await open(tester, textScale: 2);

    await tester.scrollUntilVisible(find.text('Not advice.'), 120);

    expect(tester.takeException(), isNull);
  });

  testWidgets('AiBriefBinding drops a route without a market ticker', (
    tester,
  ) async {
    Get
      ..put<AiBriefRepository>(briefs)
      ..put<MarketRepository>(markets)
      ..put<NavigationService>(FakeNavigationService())
      ..put<AnalyticsService>(RecordingAnalyticsService());
    AiBriefBinding().dependencies();

    expect(Get.find<AiBriefViewModel>().ticker, isNull);
  });

  testWidgets('a market ticker in the route reaches the view model', (
    tester,
  ) async {
    Get
      ..put<AiBriefRepository>(briefs)
      ..put<MarketRepository>(markets)
      ..put<NavigationService>(FakeNavigationService())
      ..put<AnalyticsService>(RecordingAnalyticsService());
    await tester.pumpWidget(
      GetMaterialApp(
        initialRoute: '/start',
        getPages: <GetPage<Object?>>[
          GetPage<Object?>(name: '/start', page: SizedBox.new),
          GetPage<Object?>(
            name: Routes.aiBrief,
            page: AiBriefView.new,
            binding: AiBriefBinding(),
          ),
        ],
      ),
    );
    unawaited(Get.toNamed<Object?>(Routes.aiBriefOf(ticker)));
    await tester.pumpAndSettle();

    final viewModel = Get.find<AiBriefViewModel>();
    expect(viewModel.ticker, ticker);
    expect(briefs.requested, <String>[ticker]);
    viewModel.onClose();
  });
}

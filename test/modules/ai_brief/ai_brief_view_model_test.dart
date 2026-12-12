import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/services/analytics_service.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/ai_brief.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/modules/ai_brief/ai_brief_view_model.dart';
import 'package:foresight/modules/pro/paywall_source.dart';

import '../../helpers/fake_engagement_repositories.dart';
import '../../helpers/fake_market_repository.dart';
import '../../helpers/fake_navigation_service.dart';
import '../../helpers/recording_analytics_service.dart';
import '../market_detail/market_detail_view_model_test.dart'
    show detail, ticker;

/// A brief for the sample market; [bare] has no key dates or sources.
AiBrief sampleBrief({bool bare = false}) => AiBrief.fromJson(<String, Object?>{
  'ticker': ticker,
  'summary': 'The odds rose after the sample report.',
  'keyDates': <Object?>[
    if (!bare)
      <String, Object?>{'date': '2027-01-15', 'label': 'Sample report'},
  ],
  'sources': <Object?>[
    if (!bare)
      <String, Object?>{
        'title': 'Sample source',
        'url': 'https://example.com/report',
      },
  ],
  'disclaimer': 'Not advice.',
  'generatedAt': '2026-12-12T10:00:00Z',
});

/// Answers only when [answer] completes.
class _SlowBriefs extends FakeAiBriefRepository {
  final Completer<Result<AiBrief>> answer = Completer<Result<AiBrief>>();

  @override
  Future<Result<AiBrief>> brief(String ticker) => answer.future;
}

void main() {
  late FakeAiBriefRepository briefs;
  late FakeMarketRepository markets;
  late FakeNavigationService navigation;
  late RecordingAnalyticsService analytics;

  setUp(() {
    briefs = FakeAiBriefRepository(Ok<AiBrief>(sampleBrief()));
    markets = FakeMarketRepository()
      ..onDetail = ((_) => Ok<MarketDetail>(detail()));
    navigation = FakeNavigationService();
    analytics = RecordingAnalyticsService();
  });

  AiBriefViewModel make({String? market = ticker}) => AiBriefViewModel(
    ticker: market,
    briefs: briefs,
    markets: markets,
    navigation: navigation,
    analytics: analytics,
  );

  Future<AiBriefViewModel> ready({String? market = ticker}) async {
    final viewModel = make(market: market)..onReady();
    await pumpEventQueue();
    return viewModel;
  }

  test('shows the brief and the title; tracked once', () async {
    final viewModel = await ready();
    await viewModel.load();

    expect(viewModel.state.value, isA<ViewData<AiBrief>>());
    expect(
      viewModel.titles.of(ticker),
      'Will the sample index close above 100?',
    );
    expect(briefs.requested, <String>[ticker, ticker]);
    expect(analytics.events, hasLength(1));
    expect(
      analytics.events.single,
      isA<AiBriefViewed>().having((event) => event.ticker, 'ticker', ticker),
    );
  });

  test('no brief yet is empty', () async {
    briefs.result = const Err<AiBrief>(NotFoundFailure());

    final viewModel = await ready();

    expect(viewModel.state.value, isA<ViewEmpty<AiBrief>>());
    expect(analytics.events, isEmpty);
  });

  test('Pro has ended: the paywall replaces the page', () async {
    briefs.result = const Err<AiBrief>(ProRequiredFailure());

    final viewModel = await ready();

    final call = navigation.calls.single;
    expect(call.method, 'offNamed');
    expect(call.route, Routes.pro);
    expect(call.arguments, PaywallSource.briefTeaser);
    expect(viewModel.state.value, isA<ViewLoading<AiBrief>>());
  });

  test('other failures can be retried', () async {
    briefs.result = const Err<AiBrief>(NetworkFailure());
    final viewModel = await ready();
    expect(viewModel.state.value, isA<ViewFailure<AiBrief>>());

    briefs.result = Ok<AiBrief>(sampleBrief());
    await viewModel.load();

    expect(viewModel.state.value, isA<ViewData<AiBrief>>());
  });

  test('a route without a market ticker asks for nothing', () async {
    final viewModel = await ready(market: null);

    expect(
      (viewModel.state.value as ViewFailure<AiBrief>).failure,
      isA<NotFoundFailure>(),
    );
    expect(briefs.requested, isEmpty);
  });

  test('closed: no load, and a late answer is dropped', () async {
    make()
      ..onClose()
      ..onReady();
    await pumpEventQueue();
    expect(briefs.requested, isEmpty);

    final slow = _SlowBriefs();
    briefs = slow;
    final viewModel = make()
      ..onReady()
      ..onClose();
    slow.answer.complete(Ok<AiBrief>(sampleBrief()));
    await pumpEventQueue();

    expect(viewModel.state.value, isA<ViewLoading<AiBrief>>());
    expect(analytics.events, isEmpty);
  });
}

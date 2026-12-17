import 'dart:async';

import 'package:foresight/data/datasources/mock/mock_account_state.dart';
import 'package:foresight/data/datasources/mock/mock_market_prices.dart';
import 'package:foresight/data/datasources/mock/mock_practice_state.dart';
import 'package:foresight/data/datasources/mock/mock_rejection.dart';
import 'package:foresight/data/models/candle.dart';

/// The parts of a request a [MockRoute.respond] reads.
final class MockCall {
  const MockCall({
    required this.match,
    required this.query,
    this.data,
    this.idempotencyKey,
  });

  /// Group 1 is the ticker or alert id, where the path has one.
  final RegExpMatch match;
  final Map<String, Object?> query;

  /// The JSON request body.
  final Object? data;
  final String? idempotencyKey;
}

/// One endpoint answered by `MockApiInterceptor` in the dev flavour.
final class MockRoute {
  const MockRoute({
    required this.method,
    required this.pattern,
    this.fixture,
    this.status = 200,
    this.fixtureForMatch,
    this.substituteTicker = false,
    this.pages = const <String, String>{},
    this.substituteQuery = const <String>{},
    this.echoRequest = const <String>{},
    this.transform,
    this.respond,
  });

  /// Upper-case HTTP method.
  final String method;

  /// Anchored (`^...$`) over `RequestOptions.path`, without the query.
  final RegExp pattern;

  /// Relative to `assets/mocks`; null with no [fixtureForMatch] means an
  /// empty body.
  final String? fixture;

  final int status;

  /// Picks the fixture from the path, e.g. `markets/detail/<ticker>.json`.
  /// Wins over [fixture].
  final String Function(RegExpMatch match)? fixtureForMatch;

  /// Writes match group 1 (the ticker) into the body's top-level "ticker".
  final bool substituteTicker;

  /// Fixture per `cursor` query value, for paged lists; any other cursor, or
  /// none, gets [fixture].
  final Map<String, String> pages;

  /// Query parameters written into the body's top-level keys of the same
  /// name when the request carries them, e.g. the candles `range`.
  final Set<String> substituteQuery;

  /// Top-level keys of a JSON request body written into the answer, e.g. the
  /// order's ticker and side, so a fill matches its order. Only keys the
  /// request carries, and only scalars (null included), are copied.
  final Set<String> echoRequest;

  /// Changes the answer for the request's query, after the substitutions.
  final Object? Function(Object? body, Map<String, Object?> query)? transform;

  /// Answers from the run's state, given the answer so far (null when the
  /// route has no fixture). Throws [MockRejection] for an error answer.
  final FutureOr<Object?> Function(Object? body, MockCall call)? respond;

  bool matches(String method, String path) =>
      this.method == method.toUpperCase() && pattern.hasMatch(path);
}

// TODO(backend): confirm field names and types against the real API. The
// fixtures under assets/mocks are the app's expectation of the backend.
abstract final class MockRoutes {
  /// A market ticker in a path: upper-case letters, digits, `.`, `_`, `-`.
  /// The BFF's ticker pattern (`src/markets/routes.ts`), captured.
  static const ticker = '([A-Z0-9][A-Z0-9._-]{0,99})';

  /// An alert id, as `Alert.isId` accepts it.
  static const alertId = '([A-Za-z0-9_-]{1,64})';

  /// Fixture of `GET /markets` per `cursor` query value; any other cursor, or
  /// none, gets the route's own fixture.
  static const Map<String, String> marketPages = <String, String>{
    'page_2': 'markets/list_page_2.json',
  };

  /// Filters a market page as the BFF does (`src/markets/service.ts`): by
  /// `category`, and by `q` in the title, event title or Yes subtitle,
  /// ignoring case. The cursor is left as it is.
  static Object? filterMarkets(Object? body, Map<String, Object?> query) {
    final markets = body is Map<String, Object?> ? body['markets'] : null;
    if (body is! Map<String, Object?> || markets is! List<Object?>) {
      return body;
    }
    final category = query['category'];
    final rawSearch = query['q'];
    final needle = rawSearch is String ? rawSearch.trim().toLowerCase() : '';
    bool keep(Object? market) {
      if (market is! Map<String, Object?>) return false;
      if (category is String && market['category'] != category) return false;
      if (needle.isEmpty) return true;
      final hay = <Object?>[
        market['title'],
        market['eventTitle'] ?? '',
        market['yesSubTitle'] ?? '',
      ].join(' ').toLowerCase();
      return hay.contains(needle);
    }

    return <String, Object?>{...body, 'markets': markets.where(keep).toList()};
  }

  static String marketDetailFixture(String ticker) =>
      MockMarketPrices.detailFixture(ticker);

  /// Fixture of `GET /practice/positions/<ticker>` for the markets whose
  /// sample position has settled, as the portfolio lists it.
  static const Map<String, String> settledPositions = <String, String>{
    'SAMPLE-GDP-26Q3': 'practice/position_settled.json',
  };

  /// The settled sample where the portfolio has one, else the open sample,
  /// which carries the requested ticker.
  static String practicePositionFixture(String ticker) =>
      settledPositions[ticker] ?? 'practice/position.json';

  static RegExp _path(String pattern) => RegExp('^$pattern\$');

  /// Every route, as the tests and the contract checks read them.
  static final List<MockRoute> all = build();

  /// The run's account changes on a `/me` answer; none without [account].
  static Object? Function(Object?, Map<String, Object?>)? _accountState(
    MockAccountState? account,
  ) => account == null ? null : (body, _) => account.apply(body);

  /// A market's current price, or 404 when it doesn't exist.
  static Future<int> _cents(MockMarketPrices prices, String ticker) async =>
      await prices.current(ticker) ?? (throw const MockRejection.notFound());

  /// A market page with each market at its current price.
  static Object? _livePage(MockMarketPrices prices, Object? body) {
    final markets = body is Map<String, Object?> ? body['markets'] : null;
    if (body is! Map<String, Object?> || markets is! List<Object?>) {
      return body;
    }
    return <String, Object?>{
      ...body,
      'markets': <Object?>[
        for (final market in markets)
          if (market is Map<String, Object?>) prices.live(market) else market,
      ],
    };
  }

  static Future<Object?> _candles(
    MockMarketPrices prices,
    MockCall call,
  ) async {
    final ticker = call.match[1]!;
    final cents = await _cents(prices, ticker);
    final market = (await prices.detail(ticker))!;
    final rawRange = call.query['range'];
    final range = CandleRange.values.firstWhere(
      (range) => range.apiValue == rawRange,
      orElse: () => CandleRange.day,
    );
    final interest = market['openInterest'];
    return prices.candles(
      ticker,
      cents,
      range,
      openInterest: interest is String ? double.parse(interest).round() : 0,
    );
  }

  /// Every route. With [account], the `/me` answers carry what the dev
  /// flavour changed during the run, such as a mock purchase. With [prices]
  /// and [practice], markets, trading, alerts and limits answer from the
  /// run's state instead of the fixtures (Sprint 21 spec).
  static List<MockRoute> build({
    MockAccountState? account,
    MockMarketPrices? prices,
    MockPracticeState? practice,
  }) => <MockRoute>[
    MockRoute(
      method: 'POST',
      pattern: _path('/auth/otp/request'),
      fixture: 'auth/otp_request.json',
    ),
    MockRoute(
      method: 'POST',
      pattern: _path('/auth/otp/verify'),
      fixture: 'auth/otp_verify.json',
    ),
    MockRoute(
      method: 'POST',
      pattern: _path('/auth/social'),
      fixture: 'auth/otp_verify.json',
    ),
    MockRoute(
      method: 'POST',
      pattern: _path('/auth/refresh'),
      fixture: 'auth/refresh.json',
    ),
    MockRoute(method: 'POST', pattern: _path('/auth/logout'), status: 204),
    MockRoute(method: 'POST', pattern: _path('/auth/logout-all'), status: 204),
    MockRoute(
      method: 'GET',
      pattern: _path('/me'),
      fixture: 'account/me.json',
      transform: _accountState(account),
    ),
    MockRoute(
      method: 'PATCH',
      pattern: _path('/me'),
      fixture: 'account/me.json',
      echoRequest: <String>{'displayName'},
      transform: _accountState(account),
    ),
    MockRoute(
      method: 'POST',
      pattern: _path('/me/deletion-code'),
      fixture: 'auth/otp_request.json',
    ),
    MockRoute(method: 'DELETE', pattern: _path('/me'), status: 204),
    MockRoute(
      method: 'POST',
      pattern: _path('/me/consents'),
      fixture: 'account/consents.json',
    ),
    MockRoute(
      method: 'GET',
      pattern: _path('/config'),
      fixture: 'config/config.json',
    ),
    MockRoute(
      method: 'POST',
      pattern: _path('/eligibility/check'),
      fixture: 'eligibility/check.json',
    ),
    MockRoute(
      method: 'GET',
      pattern: _path('/markets'),
      fixture: 'markets/list.json',
      pages: marketPages,
      transform: filterMarkets,
      respond: prices == null ? null : (body, _) => _livePage(prices, body),
    ),
    MockRoute(
      method: 'GET',
      pattern: _path('/markets/$ticker'),
      fixtureForMatch: (match) => marketDetailFixture(match[1]!),
      respond: prices == null
          ? null
          : (body, _) =>
                body is Map<String, Object?> ? prices.live(body) : body,
    ),
    MockRoute(
      method: 'GET',
      pattern: _path('/markets/$ticker/orderbook'),
      fixture: 'markets/orderbook.json',
      substituteTicker: true,
      respond: prices == null
          ? null
          : (_, call) async {
              final ticker = call.match[1]!;
              return MockMarketPrices.orderbook(
                ticker,
                await _cents(prices, ticker),
              );
            },
    ),
    MockRoute(
      method: 'GET',
      pattern: _path('/markets/$ticker/candles'),
      fixture: 'markets/candles.json',
      substituteTicker: true,
      substituteQuery: <String>{'range'},
      respond: prices == null ? null : (_, call) => _candles(prices, call),
    ),
    MockRoute(
      method: 'POST',
      pattern: _path('/practice/orders'),
      fixture: 'practice/order_filled.json',
      status: 201,
      echoRequest: <String>{'ticker', 'side'},
      respond: practice == null
          ? null
          : (_, call) => practice.placeOrder(call.data, call.idempotencyKey),
    ),
    MockRoute(
      method: 'GET',
      pattern: _path('/practice/portfolio'),
      fixture: 'practice/portfolio.json',
      respond: practice == null ? null : (_, _) => practice.portfolio(),
    ),
    MockRoute(
      method: 'GET',
      pattern: _path('/practice/positions/$ticker'),
      fixtureForMatch: (match) => practicePositionFixture(match[1]!),
      substituteTicker: true,
      respond: practice == null
          ? null
          : (_, call) => practice.position(call.match[1]!),
    ),
    MockRoute(
      method: 'POST',
      pattern: _path('/practice/positions/$ticker/close'),
      fixture: 'practice/position_closed.json',
      substituteTicker: true,
      respond: practice == null
          ? null
          : (_, call) => practice.close(call.match[1]!, call.idempotencyKey),
    ),
    MockRoute(
      method: 'GET',
      pattern: _path('/practice/activity'),
      fixture: 'practice/activity.json',
      respond: practice == null ? null : (_, _) => practice.activity(),
    ),
    MockRoute(
      method: 'GET',
      pattern: _path('/alerts'),
      fixture: 'alerts/list.json',
      respond: practice == null ? null : (_, _) => practice.alerts(),
    ),
    MockRoute(
      method: 'POST',
      pattern: _path('/alerts'),
      fixture: 'alerts/created.json',
      status: 201,
      echoRequest: <String>{'ticker', 'type', 'threshold'},
      respond: practice == null
          ? null
          : (_, call) => practice.createAlert(call.data),
    ),
    MockRoute(
      method: 'DELETE',
      pattern: _path('/alerts/$alertId'),
      status: 204,
      respond: practice == null
          ? null
          : (_, call) async {
              await practice.deleteAlert(call.match[1]!);
              return null;
            },
    ),
    MockRoute(method: 'POST', pattern: _path('/devices'), status: 204),
    MockRoute(
      method: 'GET',
      pattern: _path('/ai-brief/$ticker'),
      fixture: 'ai_brief/brief.json',
      substituteTicker: true,
    ),
    MockRoute(
      method: 'GET',
      pattern: _path('/referrals'),
      fixture: 'referrals/summary.json',
    ),
    MockRoute(method: 'POST', pattern: _path('/referrals/redeem'), status: 204),
    MockRoute(
      method: 'GET',
      pattern: _path('/leaderboard/friends'),
      fixture: 'referrals/leaderboard.json',
    ),
    MockRoute(
      method: 'GET',
      pattern: _path('/limits'),
      fixture: 'limits/limits.json',
      respond: practice == null ? null : (_, _) => practice.limits(),
    ),
    MockRoute(
      method: 'PUT',
      pattern: _path('/limits'),
      fixture: 'limits/limits.json',
      echoRequest: <String>{'sessionReminderMinutes'},
      respond: practice == null
          ? null
          : (_, call) => practice.setLimits(call.data),
    ),
  ];
}

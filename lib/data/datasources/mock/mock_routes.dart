import 'package:foresight/data/datasources/mock/mock_account_state.dart';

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
      'markets/detail/$ticker.json';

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

  /// Every route; with [account], the `/me` answers carry what the dev
  /// flavour changed during the run, such as a mock purchase.
  static List<MockRoute> build({MockAccountState? account}) => <MockRoute>[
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
    ),
    MockRoute(
      method: 'GET',
      pattern: _path('/markets/$ticker'),
      fixtureForMatch: (match) => marketDetailFixture(match[1]!),
    ),
    MockRoute(
      method: 'GET',
      pattern: _path('/markets/$ticker/orderbook'),
      fixture: 'markets/orderbook.json',
      substituteTicker: true,
    ),
    MockRoute(
      method: 'GET',
      pattern: _path('/markets/$ticker/candles'),
      fixture: 'markets/candles.json',
      substituteTicker: true,
      substituteQuery: <String>{'range'},
    ),
    MockRoute(
      method: 'POST',
      pattern: _path('/practice/orders'),
      fixture: 'practice/order_filled.json',
      status: 201,
      echoRequest: <String>{'ticker', 'side'},
    ),
    MockRoute(
      method: 'GET',
      pattern: _path('/practice/portfolio'),
      fixture: 'practice/portfolio.json',
    ),
    MockRoute(
      method: 'GET',
      pattern: _path('/practice/positions/$ticker'),
      fixtureForMatch: (match) => practicePositionFixture(match[1]!),
      substituteTicker: true,
    ),
    MockRoute(
      method: 'POST',
      pattern: _path('/practice/positions/$ticker/close'),
      fixture: 'practice/position_closed.json',
      substituteTicker: true,
    ),
    MockRoute(
      method: 'GET',
      pattern: _path('/practice/activity'),
      fixture: 'practice/activity.json',
    ),
    MockRoute(
      method: 'GET',
      pattern: _path('/alerts'),
      fixture: 'alerts/list.json',
    ),
    MockRoute(
      method: 'POST',
      pattern: _path('/alerts'),
      fixture: 'alerts/created.json',
      status: 201,
      echoRequest: <String>{'ticker', 'type', 'threshold'},
    ),
    MockRoute(
      method: 'DELETE',
      pattern: _path('/alerts/$alertId'),
      status: 204,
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
    ),
    MockRoute(
      method: 'PUT',
      pattern: _path('/limits'),
      fixture: 'limits/limits.json',
      echoRequest: <String>{'sessionReminderMinutes'},
    ),
  ];
}

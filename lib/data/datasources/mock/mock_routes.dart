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

  bool matches(String method, String path) =>
      this.method == method.toUpperCase() && pattern.hasMatch(path);
}

// TODO(backend): confirm field names and types against the real API. The
// fixtures under assets/mocks are the app's expectation of the backend.
abstract final class MockRoutes {
  /// A market ticker in a path: upper-case letters, digits, `.`, `_`, `-`.
  static const ticker = '([A-Z0-9][A-Z0-9._-]{1,63})';

  /// Fixture of `GET /markets` per `cursor` query value; any other cursor, or
  /// none, gets the route's own fixture.
  static const Map<String, String> marketPages = <String, String>{
    'page_2': 'markets/list_page_2.json',
  };

  static String marketDetailFixture(String ticker) =>
      'markets/detail/$ticker.json';

  static RegExp _path(String pattern) => RegExp('^$pattern\$');

  static final List<MockRoute> all = <MockRoute>[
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
    MockRoute(method: 'GET', pattern: _path('/me'), fixture: 'account/me.json'),
    MockRoute(
      method: 'PATCH',
      pattern: _path('/me'),
      fixture: 'account/me.json',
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
    ),
    MockRoute(
      method: 'GET',
      pattern: _path('/practice/portfolio'),
      fixture: 'practice/portfolio.json',
    ),
    MockRoute(
      method: 'GET',
      pattern: _path('/practice/positions/$ticker'),
      fixture: 'practice/position.json',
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
  ];
}

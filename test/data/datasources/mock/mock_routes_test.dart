import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/network/api_endpoints.dart';
import 'package:foresight/data/datasources/mock/fixture_loader.dart';
import 'package:foresight/data/datasources/mock/mock_routes.dart';
import 'package:foresight/data/models/alert.dart';

const _ticker = 'SAMPLE-CPI-27JAN';
const _alertId = 'alr_sample_1';

/// One example per route, in [MockRoutes.all] order, built from the
/// endpoints the app really calls.
final List<(String, String)> _examples = <(String, String)>[
  ('POST', ApiEndpoints.otpRequest),
  ('POST', ApiEndpoints.otpVerify),
  ('POST', ApiEndpoints.social),
  ('POST', ApiEndpoints.refresh),
  ('POST', ApiEndpoints.logout),
  ('POST', ApiEndpoints.logoutAll),
  ('GET', ApiEndpoints.me),
  ('PATCH', ApiEndpoints.me),
  ('POST', ApiEndpoints.deletionCode),
  ('DELETE', ApiEndpoints.me),
  ('POST', ApiEndpoints.consents),
  ('GET', ApiEndpoints.config),
  ('POST', ApiEndpoints.eligibilityCheck),
  ('GET', ApiEndpoints.markets),
  ('GET', ApiEndpoints.market(_ticker)),
  ('GET', ApiEndpoints.orderbook(_ticker)),
  ('GET', ApiEndpoints.candles(_ticker)),
  ('POST', ApiEndpoints.practiceOrders),
  ('GET', ApiEndpoints.practicePortfolio),
  ('GET', ApiEndpoints.practicePosition(_ticker)),
  ('POST', ApiEndpoints.closePracticePosition(_ticker)),
  ('GET', ApiEndpoints.practiceActivity),
  ('GET', ApiEndpoints.alerts),
  ('POST', ApiEndpoints.alerts),
  ('DELETE', ApiEndpoints.alert(_alertId)),
  ('POST', ApiEndpoints.devices),
  ('GET', ApiEndpoints.aiBrief(_ticker)),
  ('GET', ApiEndpoints.referrals),
  ('POST', ApiEndpoints.redeemReferral),
  ('GET', ApiEndpoints.friendsLeaderboard),
  ('GET', ApiEndpoints.limits),
  ('PUT', ApiEndpoints.limits),
];

List<int> _matching(String method, String path) => <int>[
  for (final (index, route) in MockRoutes.all.indexed)
    if (route.matches(method, path)) index,
];

Map<String, Object?> _readJson(String relativePath) =>
    jsonDecode(File('${FixtureLoader.root}/$relativePath').readAsStringSync())
        as Map<String, Object?>;

/// Tickers of every market in the list fixtures.
List<String> _listedTickers() => <String>[
  for (final page in <String>['markets/list.json', 'markets/list_page_2.json'])
    for (final market in _readJson(page)['markets']! as List<Object?>)
      (market! as Map<String, Object?>)['ticker']! as String,
];

/// Tickers of the markets the practice fixtures trade in: the dev app reads
/// their details for the titles, listed or not.
Set<String> _practiceTickers() => <String>{
  for (final (fixture, key) in <(String, String)>[
    ('practice/portfolio.json', 'positions'),
    ('practice/activity.json', 'items'),
  ])
    for (final item in _readJson(fixture)[key]! as List<Object?>)
      if ((item! as Map<String, Object?>)['ticker'] case final String ticker)
        ticker,
};

/// Every fixture a route can serve.
Set<String> _referencedFixtures() {
  // The fixture the GET route for [path] picks from the path.
  String picked(String path) {
    final route = MockRoutes.all.singleWhere(
      (route) => route.matches('GET', path),
    );
    return route.fixtureForMatch!(route.pattern.firstMatch(path)!);
  }

  return <String>{
    for (final route in MockRoutes.all) ...<String>[
      ?route.fixture,
      ...route.pages.values,
    ],
    for (final ticker in <String>{
      ..._listedTickers(),
      ..._practiceTickers(),
    }) ...<String>[
      picked(ApiEndpoints.market(ticker)),
      picked(ApiEndpoints.practicePosition(ticker)),
    ],
  };
}

void main() {
  test('one example per route', () {
    expect(_examples, hasLength(MockRoutes.all.length));
  });

  test('each example matches its own route and no other', () {
    for (final (index, (method, path)) in _examples.indexed) {
      expect(_matching(method, path), <int>[index], reason: '$method $path');
    }
  });

  test('near misses match nothing', () {
    for (final (method, path) in _examples) {
      final misses = <String>[
        '$path/',
        '$path/extra',
        'x$path',
        if (path.contains(_ticker))
          path.replaceAll(_ticker, _ticker.toLowerCase()),
      ];
      for (final miss in misses) {
        expect(_matching(method, miss), isEmpty, reason: '$method $miss');
      }
      // Every method that has no example for this path must not match it.
      final routed = <String>{
        for (final (otherMethod, otherPath) in _examples)
          if (otherPath == path) otherMethod,
      };
      for (final other in <String>['GET', 'POST', 'PUT', 'PATCH', 'DELETE']) {
        if (routed.contains(other)) continue;
        expect(_matching(other, path), isEmpty, reason: '$other $path');
      }
    }
  });

  test('patterns are anchored and methods upper case', () {
    for (final route in MockRoutes.all) {
      expect(route.pattern.pattern, startsWith('^'));
      expect(route.pattern.pattern, endsWith(r'$'));
      expect(route.method, route.method.toUpperCase());
    }
  });

  test('a request method matches in any case', () {
    expect(_matching('get', ApiEndpoints.me), hasLength(1));
  });

  test('statuses: 204 without a body for logout, deletions, devices and '
      'redeeming a code; 201 for orders and alerts', () {
    for (final (index, route) in MockRoutes.all.indexed) {
      final (method, path) = _examples[index];
      final expected = switch ((method, path)) {
        ('POST', ApiEndpoints.logout || ApiEndpoints.logoutAll) => 204,
        ('POST', ApiEndpoints.devices || ApiEndpoints.redeemReferral) => 204,
        ('DELETE', _) => 204,
        ('POST', ApiEndpoints.practiceOrders || ApiEndpoints.alerts) => 201,
        _ => 200,
      };
      expect(route.status, expected, reason: '$method $path');
      if (expected == 204) {
        expect(route.fixture, isNull);
        expect(route.fixtureForMatch, isNull);
      }
    }
  });

  test('the alert id pattern is the one Alert.isId accepts', () {
    final id = RegExp('^${MockRoutes.alertId}\$');
    for (final sample in <String>[
      'alr_sample_1',
      'A',
      'a-b_C9',
      'x' * 64,
      '',
      'x' * 65,
      'alr/1',
      'alr 1',
      'alr.1',
    ]) {
      expect(id.hasMatch(sample), Alert.isId(sample), reason: sample);
    }
  });

  test('the ticker pattern', () {
    final ticker = RegExp('^${MockRoutes.ticker}\$');
    for (final valid in <String>[
      'SAMPLE-CPI-27JAN',
      'SAMPLE-BTC-27JAN-100K',
      'SAMPLE-FILM-27-BESTPIC',
      'A',
      'A1',
      'X.Y_Z-9',
      'A' * 100,
    ]) {
      expect(ticker.hasMatch(valid), isTrue, reason: valid);
    }
    for (final invalid in <String>[
      '',
      'sample-cpi',
      '-SAMPLE',
      '.SAMPLE',
      'SAMPLE/CPI',
      'SAMPLE CPI',
      'A' * 101,
    ]) {
      expect(ticker.hasMatch(invalid), isFalse, reason: invalid);
    }
  });

  test('the list is paged by cursor; candles echo the range', () {
    final list = MockRoutes.all[_matching('GET', ApiEndpoints.markets).single];
    final candles =
        MockRoutes.all[_matching('GET', ApiEndpoints.candles(_ticker)).single];

    expect(list.pages, <String, String>{'page_2': 'markets/list_page_2.json'});
    expect(candles.substituteQuery, <String>{'range'});
    expect(candles.substituteTicker, isTrue);
  });

  group('the market list filters like the BFF', () {
    Map<String, Object?> market(
      String ticker,
      String category, {
      String title = 'Title',
      String? eventTitle,
      String? yesSubTitle,
    }) => <String, Object?>{
      'ticker': ticker,
      'category': category,
      'title': title,
      'eventTitle': eventTitle,
      'yesSubTitle': yesSubTitle,
    };
    final page = <String, Object?>{
      'markets': <Object?>[
        market('A', 'crypto', title: 'Bitcoin above 100K'),
        market('B', 'economy', eventTitle: 'CPI release'),
        market('C', 'economy', yesSubTitle: 'Above 0.3%'),
        'not a market',
      ],
      'nextCursor': 'page_2',
    };
    List<Object?> tickers(Object? body) => <Object?>[
      for (final market
          in (body! as Map<String, Object?>)['markets']! as List<Object?>)
        (market! as Map<String, Object?>)['ticker'],
    ];

    test('by category', () {
      final body = MockRoutes.filterMarkets(page, <String, Object?>{
        'category': 'economy',
      });

      expect(tickers(body), <String>['B', 'C']);
      expect((body! as Map<String, Object?>)['nextCursor'], 'page_2');
    });

    test('by search in the title, event title or Yes subtitle', () {
      List<Object?> search(String q) =>
          tickers(MockRoutes.filterMarkets(page, <String, Object?>{'q': q}));

      expect(search('BITCOIN'), <String>['A']);
      expect(search(' cpi '), <String>['B']);
      expect(search('0.3%'), <String>['C']);
      expect(search('nothing'), isEmpty);
      expect(search('   '), <String>['A', 'B', 'C']);
      expect(
        tickers(
          MockRoutes.filterMarkets(page, <String, Object?>{
            'category': 'crypto',
            'q': 'cpi',
          }),
        ),
        isEmpty,
      );
    });

    test('anything that is not a market page is left alone', () {
      final noList = <String, Object?>{'markets': 'x'};

      expect(MockRoutes.filterMarkets(null, const <String, Object?>{}), isNull);
      expect(
        MockRoutes.filterMarkets(noList, const <String, Object?>{}),
        same(noList),
      );
      expect(
        tickers(MockRoutes.filterMarkets(page, const <String, Object?>{})),
        <String>['A', 'B', 'C'],
        reason: 'only markets are kept',
      );
    });
  });

  test('every fixture a route can serve exists', () {
    for (final fixture in _referencedFixtures()) {
      expect(
        File('${FixtureLoader.root}/$fixture').existsSync(),
        isTrue,
        reason: fixture,
      );
    }
  });

  test('every JSON file under assets/mocks is served by a route', () {
    final onDisk = <String>{
      for (final entity in Directory(
        FixtureLoader.root,
      ).listSync(recursive: true))
        if (entity is File && entity.path.endsWith('.json'))
          entity.path.substring(FixtureLoader.root.length + 1),
    };

    expect(onDisk, _referencedFixtures());
  });

  test('every fixture folder ships in the dev flavour only', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final folders = <String>{
      for (final fixture in _referencedFixtures())
        fixture.substring(0, fixture.lastIndexOf('/') + 1),
    };

    for (final folder in folders) {
      expect(
        pubspec,
        contains(
          '    - path: ${FixtureLoader.root}/$folder\n'
          '      flavors: [dev]\n',
        ),
        reason: folder,
      );
    }
  });
}

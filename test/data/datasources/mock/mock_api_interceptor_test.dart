import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/errors/app_exception.dart';
import 'package:foresight/core/network/api_client.dart';
import 'package:foresight/core/network/api_endpoints.dart';
import 'package:foresight/core/network/auth_token_api.dart';
import 'package:foresight/data/datasources/mock/fixture_loader.dart';
import 'package:foresight/data/datasources/mock/mock_api_interceptor.dart';
import 'package:foresight/data/datasources/mock/mock_routes.dart';

import '../../../helpers/disk_asset_bundle.dart';
import '../../../helpers/fake_http_adapter.dart';

const _tickers = <String>[
  'SAMPLE-CPI-27JAN',
  'SAMPLE-BTC-27JAN-100K',
  'SAMPLE-FILM-27-BESTPIC',
  'SAMPLE-NYC-SNOW-27JAN',
];

Object? _fixture(String relativePath) =>
    jsonDecode(File('${FixtureLoader.root}/$relativePath').readAsStringSync());

Map<String, Object?> _fixtureWith(
  String relativePath,
  Map<String, Object?> changes,
) => <String, Object?>{
  ...(_fixture(relativePath)! as Map<String, Object?>),
  ...changes,
};

/// Serves fixed text per asset key.
final class _MemoryBundle extends CachingAssetBundle {
  _MemoryBundle(this.files);

  final Map<String, String> files;

  @override
  Future<ByteData> load(String key) async {
    final text = files[key];
    if (text == null) throw FlutterError('Unable to load asset: "$key".');
    return ByteData.sublistView(utf8.encode(text));
  }
}

/// Records which phases the other interceptors saw.
final class _Spy extends Interceptor {
  final List<String> calls = <String>[];

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    calls.add('request ${options.path}');
    handler.next(options);
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    calls.add('response ${response.statusCode}');
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    calls.add('error ${err.response?.statusCode}');
    handler.next(err);
  }
}

void main() {
  late FakeHttpAdapter network;
  late List<Duration> delays;

  Dio build({
    FixtureLoader? fixtures,
    List<MockRoute>? routes,
    Duration? latency,
    List<Interceptor> before = const <Interceptor>[],
  }) {
    final mock = latency == null
        ? MockApiInterceptor(
            fixtures: fixtures ?? FixtureLoader(bundle: DiskAssetBundle()),
            routes: routes,
            delay: (duration) async => delays.add(duration),
          )
        : MockApiInterceptor(
            fixtures: fixtures ?? FixtureLoader(bundle: DiskAssetBundle()),
            routes: routes,
            latency: latency,
            delay: (duration) async => delays.add(duration),
          );
    return Dio(BaseOptions(baseUrl: 'https://api.invalid/v1'))
      ..httpClientAdapter = network
      ..interceptors.addAll(<Interceptor>[...before, mock]);
  }

  Future<Response<Object?>> send(
    Dio dio,
    String method,
    String path, {
    Map<String, Object?>? query,
  }) => dio.request<Object?>(
    path,
    queryParameters: query,
    options: Options(method: method),
  );

  Future<DioException> failure(Future<Object?> request) async {
    try {
      await request;
    } on DioException catch (error) {
      return error;
    }
    fail('expected a DioException');
  }

  setUp(() {
    network = FakeHttpAdapter();
    delays = <Duration>[];
  });

  tearDown(() {
    expect(network.requests, isEmpty, reason: 'nothing may reach the network');
  });

  test('every plain route answers with its status and fixture', () async {
    final dio = build();
    final cases = <(String, String, int, String?)>[
      ('POST', ApiEndpoints.otpRequest, 200, 'auth/otp_request.json'),
      ('POST', ApiEndpoints.otpVerify, 200, 'auth/otp_verify.json'),
      ('POST', ApiEndpoints.social, 200, 'auth/otp_verify.json'),
      ('POST', ApiEndpoints.refresh, 200, 'auth/refresh.json'),
      ('POST', ApiEndpoints.logout, 204, null),
      ('POST', ApiEndpoints.logoutAll, 204, null),
      ('GET', ApiEndpoints.me, 200, 'account/me.json'),
      ('GET', ApiEndpoints.config, 200, 'config/config.json'),
      ('POST', ApiEndpoints.eligibilityCheck, 200, 'eligibility/check.json'),
      ('GET', ApiEndpoints.markets, 200, 'markets/list.json'),
      ('POST', ApiEndpoints.practiceOrders, 201, 'practice/order_filled.json'),
      ('GET', ApiEndpoints.practicePortfolio, 200, 'practice/portfolio.json'),
      ('GET', ApiEndpoints.practiceActivity, 200, 'practice/activity.json'),
      ('GET', ApiEndpoints.alerts, 200, 'alerts/list.json'),
      ('POST', ApiEndpoints.alerts, 201, 'alerts/created.json'),
      ('DELETE', ApiEndpoints.alert('alr_sample_1'), 204, null),
      ('POST', ApiEndpoints.devices, 204, null),
      ('GET', ApiEndpoints.referrals, 200, 'referrals/summary.json'),
      ('POST', ApiEndpoints.redeemReferral, 204, null),
      (
        'GET',
        ApiEndpoints.friendsLeaderboard,
        200,
        'referrals/leaderboard.json',
      ),
      ('GET', ApiEndpoints.limits, 200, 'limits/limits.json'),
      ('PUT', ApiEndpoints.limits, 200, 'limits/limits.json'),
    ];

    for (final (method, path, status, fixture) in cases) {
      final response = await send(dio, method, path);

      expect(response.statusCode, status, reason: '$method $path');
      expect(
        response.data,
        fixture == null ? isNull : _fixture(fixture),
        reason: '$method $path',
      );
    }
  });

  test("a practice fill echoes the order's ticker and side", () async {
    final dio = build();

    final response = await dio.post<Object?>(
      ApiEndpoints.practiceOrders,
      data: <String, Object?>{
        'ticker': 'SAMPLE-BTC-27JAN-100K',
        'side': 'no',
        'amount': '25.00',
        'contracts': 1,
      },
    );

    expect(response.statusCode, 201);
    expect(
      response.data,
      _fixtureWith('practice/order_filled.json', <String, Object?>{
        'ticker': 'SAMPLE-BTC-27JAN-100K',
        'side': 'no',
      }),
    );
    // Only the named keys, and only scalars, are echoed.
    final odd = await dio.post<Object?>(
      ApiEndpoints.practiceOrders,
      data: <String, Object?>{
        'side': <Object?>['no'],
        'ticker': <String, Object?>{'a': 1},
      },
    );
    expect(odd.data, _fixture('practice/order_filled.json'));
  });

  test("a new alert echoes the request's ticker, type and threshold", () async {
    final dio = build();

    final custom = await dio.post<Object?>(
      ApiEndpoints.alerts,
      data: <String, Object?>{
        'ticker': 'SAMPLE-CPI-27JAN',
        'type': 'price_above',
        'threshold': '0.6000',
      },
    );
    final standard = await dio.post<Object?>(
      ApiEndpoints.alerts,
      data: <String, Object?>{'ticker': 'SAMPLE-CPI-27JAN', 'type': 'result'},
    );

    expect(
      custom.data,
      _fixtureWith('alerts/created.json', <String, Object?>{
        'ticker': 'SAMPLE-CPI-27JAN',
        'type': 'price_above',
        'threshold': '0.6000',
      }),
    );
    expect(
      standard.data,
      _fixtureWith('alerts/created.json', <String, Object?>{
        'ticker': 'SAMPLE-CPI-27JAN',
        'type': 'result',
      }),
    );
  });

  test('limits and the display name echo what was saved', () async {
    final dio = build();

    final on = await dio.put<Object?>(
      ApiEndpoints.limits,
      data: <String, Object?>{'sessionReminderMinutes': 30},
    );
    final off = await dio.put<Object?>(
      ApiEndpoints.limits,
      data: <String, Object?>{'sessionReminderMinutes': null},
    );
    final named = await dio.patch<Object?>(
      ApiEndpoints.me,
      data: <String, Object?>{'displayName': 'Sample Renamed'},
    );

    expect(
      on.data,
      _fixtureWith('limits/limits.json', <String, Object?>{
        'sessionReminderMinutes': 30,
      }),
    );
    expect(off.data, _fixture('limits/limits.json'));
    expect(
      named.data,
      _fixtureWith('account/me.json', <String, Object?>{
        'displayName': 'Sample Renamed',
      }),
    );
  });

  test('each market has its own detail fixture', () async {
    final dio = build();

    for (final ticker in _tickers) {
      final response = await send(dio, 'GET', ApiEndpoints.market(ticker));

      expect(response.data, _fixture('markets/detail/$ticker.json'));
    }
  });

  test('generic fixtures carry the requested ticker', () async {
    final dio = build();
    const ticker = 'SAMPLE-BTC-27JAN-100K';
    final cases = <(String, String, String)>[
      ('GET', ApiEndpoints.orderbook(ticker), 'markets/orderbook.json'),
      ('GET', ApiEndpoints.candles(ticker), 'markets/candles.json'),
      ('GET', ApiEndpoints.practicePosition(ticker), 'practice/position.json'),
      ('GET', ApiEndpoints.aiBrief(ticker), 'ai_brief/brief.json'),
      (
        'POST',
        ApiEndpoints.closePracticePosition(ticker),
        'practice/position_closed.json',
      ),
    ];

    for (final (method, path, fixture) in cases) {
      final response = await send(dio, method, path);

      expect(
        response.data,
        _fixtureWith(fixture, <String, Object?>{'ticker': ticker}),
        reason: path,
      );
    }
  });

  test('a settled sample position answers as the portfolio lists it', () async {
    final dio = build();

    for (final MapEntry(key: ticker, value: fixture)
        in MockRoutes.settledPositions.entries) {
      final response = await send(
        dio,
        'GET',
        ApiEndpoints.practicePosition(ticker),
      );

      expect(response.data, _fixture(fixture), reason: ticker);
    }
  });

  test('candles echo the requested range', () async {
    final dio = build();
    final path = ApiEndpoints.candles(_tickers.first);

    final week = await send(dio, 'GET', path, query: {'range': '1W'});
    final plain = await send(dio, 'GET', path);

    expect((week.data! as Map<String, Object?>)['range'], '1W');
    expect((plain.data! as Map<String, Object?>)['range'], '1D');
  });

  test('the market list is paged by cursor', () async {
    final dio = build();
    final page1 = _fixture('markets/list.json');
    final page2 = _fixture('markets/list_page_2.json');

    Future<Object?> list({String? cursor}) async => (await send(
      dio,
      'GET',
      ApiEndpoints.markets,
      query: cursor == null ? null : <String, Object?>{'cursor': cursor},
    )).data;

    expect(await list(), page1);
    expect(await list(cursor: 'page_2'), page2);
    expect(await list(cursor: 'page_9'), page1);
    expect(
      (await send(dio, 'GET', '${ApiEndpoints.markets}?cursor=page_2')).data,
      page2,
    );
    // A malformed query is ignored.
    expect((await send(dio, 'GET', '/markets?cursor=%ZZ')).data, page1);
  });

  test('an unknown route is a 404 DioException', () async {
    final dio = build();

    for (final (method, path) in <(String, String)>[
      ('GET', '/nope'),
      ('GET', ApiEndpoints.refresh),
      ('GET', '${ApiEndpoints.me}/'),
    ]) {
      final error = await failure(send(dio, method, path));

      expect(error.type, DioExceptionType.badResponse, reason: path);
      expect(error.response?.statusCode, 404, reason: path);
      expect(error.response?.data, <String, Object?>{
        'error': <String, Object?>{'code': 'not_found'},
      });
    }
  });

  test('a ticker without a detail fixture is a 404', () async {
    final error = await failure(
      send(build(), 'GET', ApiEndpoints.market('SAMPLE-UNKNOWN')),
    );

    expect(error.response?.statusCode, 404);
  });

  test('an unreadable fixture is a 500', () async {
    final dio = build(
      fixtures: FixtureLoader(
        bundle: _MemoryBundle(<String, String>{
          'assets/mocks/broken.json': '{"cut": ',
        }),
      ),
      routes: <MockRoute>[
        MockRoute(
          method: 'GET',
          pattern: RegExp(r'^/broken$'),
          fixture: 'broken.json',
        ),
        MockRoute(
          method: 'GET',
          pattern: RegExp(r'^/gone$'),
          fixture: 'gone.json',
        ),
      ],
    );

    for (final path in <String>['/broken', '/gone']) {
      final error = await failure(send(dio, 'GET', path));

      expect(error.response?.statusCode, 500, reason: path);
      expect(error.response?.data, <String, Object?>{
        'error': <String, Object?>{'code': 'mock_fixture_unreadable'},
      });
    }
  });

  test('waits the latency before every answer', () async {
    await send(build(), 'GET', ApiEndpoints.me);
    await failure(send(build(), 'GET', '/nope'));
    await send(
      build(latency: const Duration(seconds: 1)),
      'GET',
      ApiEndpoints.config,
    );

    expect(delays, const <Duration>[
      Duration(milliseconds: 250),
      Duration(milliseconds: 250),
      Duration(seconds: 1),
    ]);
  });

  test('the default delay really waits', () {
    fakeAsync((async) {
      final dio = Dio()
        ..httpClientAdapter = network
        ..interceptors.add(
          MockApiInterceptor(
            fixtures: FixtureLoader(
              bundle: _MemoryBundle(<String, String>{
                'assets/mocks/config/config.json': '{"ok": true}',
              }),
            ),
          ),
        );
      Response<Object?>? response;
      unawaited(
        dio.get<Object?>(ApiEndpoints.config).then((value) => response = value),
      );

      async.elapse(const Duration(milliseconds: 249));
      expect(response, isNull);
      async.elapse(const Duration(milliseconds: 1));
      expect(response?.data, <String, Object?>{'ok': true});
    });
  });

  test('answers go through the other interceptors like network ones', () async {
    final spy = _Spy();
    final dio = build(before: <Interceptor>[spy]);

    await send(dio, 'GET', ApiEndpoints.me);
    await failure(send(dio, 'GET', '/nope'));

    expect(spy.calls, <String>[
      'request /me',
      'response 200',
      'request /nope',
      'error 404',
    ]);
  });

  test('works under the real API client and token API', () async {
    final dio = build();
    final client = DioApiClient(dio);

    final me = await client.get(ApiEndpoints.me);
    expect((me! as Map<Object?, Object?>)['id'], 'usr_sample_1');
    expect(await client.post(ApiEndpoints.logout), isNull);
    await expectLater(client.get('/nope'), throwsA(isA<NotFoundException>()));

    final tokens = await DioAuthTokenApi(
      dio,
      now: () => DateTime.utc(2026, 12, 11, 9),
    ).refresh('mock-refresh-token-1');
    expect(tokens.accessToken, 'mock-access-token-2');
    expect(tokens.refreshToken, 'mock-refresh-token-2');
    expect(tokens.accessTokenExpiresAt, DateTime.utc(2026, 12, 11, 9, 15));
  });
}

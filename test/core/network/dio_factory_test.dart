import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/config/env.dart';
import 'package:foresight/core/config/flavor.dart';
import 'package:foresight/core/network/certificate_pinning.dart';
import 'package:foresight/core/network/dio_factory.dart';
import 'package:foresight/core/network/interceptors/app_check_interceptor.dart';
import 'package:foresight/core/network/interceptors/auth_interceptor.dart';
import 'package:foresight/core/network/interceptors/request_id_interceptor.dart';
import 'package:foresight/core/network/interceptors/retry_interceptor.dart';

import '../../helpers/fake_app_check_service.dart';
import '../../helpers/fake_http_adapter.dart';
import '../../helpers/fake_session_manager.dart';

/// Always returns [value].
final class _FixedRandom implements Random {
  _FixedRandom(this.value);

  final double value;

  @override
  double nextDouble() => value;

  @override
  int nextInt(int max) => (value * max).floor();

  @override
  bool nextBool() => value >= 0.5;
}

final class _MarkerA extends Interceptor;

final class _MarkerB extends Interceptor;

/// The interceptors this app added, without Dio's own built-in one (which
/// `package:dio` does not export).
List<Type> _ours(Dio dio) => <Type>[
  for (final interceptor in dio.interceptors)
    if ('${interceptor.runtimeType}' != 'ImplyContentTypeInterceptor')
      interceptor.runtimeType,
];

DioFactory _factory(
  Env env, {
  List<Interceptor> trailing = const <Interceptor>[],
  HttpClientAdapter? adapter,
}) => DioFactory(
  env: env,
  pinner: CertificatePinner(const PinningConfig.disabled()),
  appCheck: FakeAppCheckService(),
  trailingInterceptors: trailing,
  adapter: adapter,
);

void main() {
  final staging = Env.forFlavor(Flavor.staging);
  final dev = Env.forFlavor(Flavor.dev);

  group('DioFactory', () {
    test('both instances talk only to the flavour base URL with the '
        'contract timeouts', () {
      final factory = _factory(staging);
      for (final dio in <Dio>[
        factory.createAuthDio(),
        factory.createApiDio(FakeSessionManager()),
      ]) {
        final options = dio.options;
        expect(options.followRedirects, isFalse);
        expect(options.baseUrl, staging.apiBaseUrl.toString());
        expect(options.connectTimeout, const Duration(seconds: 10));
        expect(options.receiveTimeout, const Duration(seconds: 20));
        expect(options.sendTimeout, const Duration(seconds: 20));
        expect(options.responseType, ResponseType.json);
        expect(options.contentType, Headers.jsonContentType);
      }
    });

    test('neither client sends requests outside the BFF origin', () async {
      final adapter = FakeHttpAdapter();
      final factory = _factory(staging, adapter: adapter);
      for (final dio in [
        factory.createAuthDio(),
        factory.createApiDio(FakeSessionManager()),
      ]) {
        await expectLater(
          dio.get<Object?>('https://other.invalid/me'),
          throwsA(isA<DioException>()),
        );
      }
      expect(adapter.requests, isEmpty);
    });

    test('the api Dio chain is request id, App Check, auth, retry', () {
      final dio = _factory(staging).createApiDio(FakeSessionManager());

      expect(_ours(dio), <Type>[
        InterceptorsWrapper,
        RequestIdInterceptor,
        AppCheckInterceptor,
        AuthInterceptor,
        RetryInterceptor,
      ]);
    });

    test('the auth Dio has no auth interceptor', () {
      final dio = _factory(staging).createAuthDio();

      expect(_ours(dio), <Type>[
        InterceptorsWrapper,
        RequestIdInterceptor,
        AppCheckInterceptor,
        RetryInterceptor,
      ]);
    });

    test('with mock data there is no App Check interceptor', () {
      final factory = _factory(dev);

      expect(_ours(factory.createApiDio(FakeSessionManager())), <Type>[
        InterceptorsWrapper,
        RequestIdInterceptor,
        AuthInterceptor,
        RetryInterceptor,
      ]);
      expect(_ours(factory.createAuthDio()), <Type>[
        InterceptorsWrapper,
        RequestIdInterceptor,
        RetryInterceptor,
      ]);
    });

    test('trailing interceptors come last, in the given order', () {
      final a = _MarkerA();
      final b = _MarkerB();
      final factory = _factory(staging, trailing: <Interceptor>[a, b]);

      for (final dio in <Dio>[
        factory.createAuthDio(),
        factory.createApiDio(FakeSessionManager()),
      ]) {
        final list = dio.interceptors.toList();
        expect(list[list.length - 2], same(a));
        expect(list.last, same(b));
      }
    });

    test('uses the given adapter, else the pinner', () async {
      final adapter = FakeHttpAdapter();
      final dio = _factory(staging, adapter: adapter).createAuthDio();
      await dio.get<Object?>('/config');
      expect(
        adapter.requests.single.uri.toString(),
        '${staging.apiBaseUrl}/config',
      );

      final pinned = _factory(staging).createAuthDio();
      expect(pinned.httpClientAdapter, isNot(same(adapter)));
      expect(pinned.httpClientAdapter, isA<HttpClientAdapter>());
    });
  });

  group('RetryPolicy.delayFor', () {
    const policy = RetryPolicy();

    test('defaults: 3 retries, 500 ms base, 8 s cap', () {
      expect(policy.maxRetries, 3);
      expect(policy.baseDelay, const Duration(milliseconds: 500));
      expect(policy.maxDelay, const Duration(seconds: 8));
    });

    test('full jitter between zero and base × 2^attempt', () {
      expect(
        policy.delayFor(0, random: _FixedRandom(1)),
        const Duration(milliseconds: 500),
      );
      expect(
        policy.delayFor(1, random: _FixedRandom(1)),
        const Duration(seconds: 1),
      );
      expect(
        policy.delayFor(2, random: _FixedRandom(0.5)),
        const Duration(seconds: 1),
      );
      expect(policy.delayFor(3, random: _FixedRandom(0)), Duration.zero);
    });

    test('never above maxDelay, even for huge attempts', () {
      expect(
        policy.delayFor(5, random: _FixedRandom(1)),
        const Duration(seconds: 8),
      );
      expect(
        policy.delayFor(1000, random: _FixedRandom(1)),
        const Duration(seconds: 8),
      );
    });

    test('Retry-After wins, capped at maxDelay', () {
      expect(
        policy.delayFor(
          0,
          random: _FixedRandom(0),
          retryAfter: const Duration(seconds: 3),
        ),
        const Duration(seconds: 3),
      );
      expect(
        policy.delayFor(
          0,
          random: _FixedRandom(0),
          retryAfter: const Duration(minutes: 5),
        ),
        const Duration(seconds: 8),
      );
    });
  });
}

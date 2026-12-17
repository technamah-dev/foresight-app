import 'dart:async';

import 'package:dio/dio.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/errors/app_exception.dart';
import 'package:foresight/core/network/api_client.dart';
import 'package:foresight/core/network/interceptors/app_check_interceptor.dart';
import 'package:foresight/core/security/app_check_service.dart';

import '../../../helpers/fake_app_check_service.dart';
import '../../../helpers/fake_http_adapter.dart';

/// Like the real service: answers null after its own timeout when the
/// provider hangs.
final class _SlowAppCheckService implements AppCheckService {
  @override
  AppCheckStatus get status => AppCheckStatus.active;

  @override
  Future<void> activate() async {}

  @override
  Future<String?> getToken() => Completer<String?>().future.timeout(
    const Duration(seconds: 5),
    onTimeout: () => null,
  );
}

final class _ThrowingAppCheckService extends FakeAppCheckService {
  @override
  Future<String?> getToken() => throw StateError('contract broken');
}

void main() {
  late FakeHttpAdapter adapter;

  Dio dioWith(AppCheckService appCheck) =>
      Dio(BaseOptions(baseUrl: 'https://api.test.invalid/v1'))
        ..httpClientAdapter = adapter
        ..interceptors.add(AppCheckInterceptor(appCheck));

  setUp(() => adapter = FakeHttpAdapter());

  test('release policy refuses missing attestation before sending', () async {
    final dio = Dio(BaseOptions(baseUrl: 'https://api.test.invalid/v1'))
      ..httpClientAdapter = adapter
      ..interceptors.add(
        AppCheckInterceptor(FakeAppCheckService(), requireToken: true),
      );
    await expectLater(
      DioApiClient(dio).get('/me'),
      throwsA(isA<IntegrityException>()),
    );
    expect(adapter.requests, isEmpty);
  });

  test('sets X-Firebase-AppCheck when a token exists', () async {
    final appCheck = FakeAppCheckService(
      status: AppCheckStatus.active,
      token: 'app-check-token',
    );

    await dioWith(appCheck).get<Object?>('/markets');

    expect(
      adapter.requests.single.headers[ApiHeaders.appCheck],
      'app-check-token',
    );
    expect(appCheck.getTokenCalls, 1);
  });

  test('sends the request without the header when there is no token', () async {
    for (final token in <String?>[null, '']) {
      adapter.requests.clear();
      await dioWith(FakeAppCheckService(token: token)).get<Object?>('/markets');

      expect(
        adapter.requests.single.headers.containsKey(ApiHeaders.appCheck),
        isFalse,
      );
    }
  });

  test('a service that throws does not block the request', () async {
    await dioWith(_ThrowingAppCheckService()).get<Object?>('/markets');

    expect(
      adapter.requests.single.headers.containsKey(ApiHeaders.appCheck),
      isFalse,
    );
  });

  test('a slow provider delays the request by at most 5 s', () {
    fakeAsync((async) {
      var done = false;
      unawaited(
        dioWith(_SlowAppCheckService())
            .get<Object?>('/markets')
            .then((_) => done = true),
      );

      async.elapse(const Duration(seconds: 4));
      expect(adapter.requests, isEmpty);

      async.elapse(const Duration(seconds: 2));
      expect(adapter.requests, hasLength(1));
      expect(
        adapter.requests.single.headers.containsKey(ApiHeaders.appCheck),
        isFalse,
      );
      async.flushMicrotasks();
      expect(done, isTrue);
    });
  });
}

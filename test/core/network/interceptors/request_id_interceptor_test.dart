import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/network/api_client.dart';
import 'package:foresight/core/network/interceptors/request_id_interceptor.dart';

import '../../../helpers/fake_http_adapter.dart';

final _uuidV4 = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
);

void main() {
  late FakeHttpAdapter adapter;
  late Dio dio;

  setUp(() {
    adapter = FakeHttpAdapter();
    dio = Dio(BaseOptions(baseUrl: 'https://api.test.invalid/v1'))
      ..httpClientAdapter = adapter
      ..interceptors.add(RequestIdInterceptor());
  });

  String? idOf(RequestOptions options) =>
      options.headers[ApiHeaders.requestId] as String?;

  test('sets X-Request-Id to a UUID v4', () async {
    await dio.get<Object?>('/markets');

    expect(idOf(adapter.requests.single), matches(_uuidV4));
  });

  test('every request gets its own id', () async {
    for (var i = 0; i < 20; i++) {
      await dio.get<Object?>('/markets');
    }

    final ids = adapter.requests.map(idOf).toSet();
    expect(ids, hasLength(20));
  });

  test('keeps an id that is already there, so a retry keeps its id', () async {
    await dio.get<Object?>(
      '/markets',
      options: Options(
        headers: <String, Object?>{ApiHeaders.requestId: 'first-attempt-id'},
      ),
    );

    expect(idOf(adapter.requests.single), 'first-attempt-id');
  });

  test('replaces an empty id', () async {
    await dio.get<Object?>(
      '/markets',
      options: Options(headers: <String, Object?>{ApiHeaders.requestId: ''}),
    );

    expect(idOf(adapter.requests.single), matches(_uuidV4));
  });
}

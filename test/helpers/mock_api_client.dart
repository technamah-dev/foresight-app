import 'package:dio/dio.dart';
import 'package:foresight/core/network/api_client.dart';
import 'package:foresight/data/datasources/mock/fixture_loader.dart';
import 'package:foresight/data/datasources/mock/mock_api_interceptor.dart';
import 'package:foresight/data/datasources/mock/mock_routes.dart';

import 'disk_asset_bundle.dart';
import 'fake_http_adapter.dart';

/// The real API client answered by the dev mock API from `assets/mocks`,
/// without delay. A request that gets past the mock fails the test. [routes]
/// replaces `MockRoutes.all`, such as `MockRoutes.build(account: ...)`.
ApiClient mockApiClient({List<MockRoute>? routes}) => DioApiClient(
  Dio(BaseOptions(baseUrl: 'https://api.invalid/v1'))
    ..httpClientAdapter = FakeHttpAdapter(
      (options) => throw StateError('left the mock: ${options.path}'),
    )
    ..interceptors.add(
      MockApiInterceptor(
        fixtures: FixtureLoader(bundle: DiskAssetBundle()),
        routes: routes,
        delay: (_) async {},
      ),
    ),
);

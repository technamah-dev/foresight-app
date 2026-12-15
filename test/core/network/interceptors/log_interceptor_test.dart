import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/network/interceptors/log_interceptor.dart';
import 'package:foresight/core/security/redactor.dart';
import 'package:foresight/core/utils/logger.dart';

import '../../../helpers/fake_http_adapter.dart';
import '../../../helpers/recording_logger.dart';

const String _mask = Redactor.mask;

void main() {
  late RecordingLogger logger;
  late FakeHttpAdapter adapter;
  late Dio dio;
  late DateTime now;

  setUp(() {
    logger = RecordingLogger();
    adapter = FakeHttpAdapter((options) {
      // Each request takes 123 ms on the injected clock.
      now = now.add(const Duration(milliseconds: 123));
      return FakeHttpAdapter.json(200, const <String, Object?>{});
    });
    now = DateTime.utc(2026, 12, 11, 9);
    dio = Dio(BaseOptions(baseUrl: 'https://api.invalid/v1'))
      ..httpClientAdapter = adapter
      ..interceptors.add(
        RedactingLogInterceptor(logger: logger, now: () => now),
      );
  });

  test('alert identifiers stay out of requests and responses', () async {
    await dio.delete<Object?>('/alerts/private-id');
    expect(logger.lines.join(), isNot(contains('private-id')));
  });

  test('a request and its response', () async {
    await dio.get<Object?>(
      '/markets',
      queryParameters: <String, Object?>{
        'category': 'economy',
        'q': 'sample search',
        'cursor': 'page_2',
        'status': 'open',
        'range': '1d',
        'email': 'sample@example.com',
      },
    );

    final request =
        '→ GET /markets?${<String>['category=economy', 'q=$_mask', 'cursor=$_mask', 'status=open', 'range=1d', 'email=$_mask'].join('&')}';
    expect(logger.messagesAt(LogLevel.debug), <String>[
      request,
      '← 200 GET /markets 123ms',
    ]);
    expect(logger.records.map((record) => record.level).toSet(), <LogLevel>{
      LogLevel.debug,
    });
  });

  test('a query written into the path is masked the same way', () async {
    await dio.post<Object?>('/practice/orders?cursor=abc&ticker=SAMPLE-X');

    expect(logger.messagesAt(LogLevel.debug), <String>[
      '→ POST /practice/orders?cursor=$_mask&ticker=$_mask',
      '← 200 POST /practice/orders 123ms',
    ]);
  });

  test('list values of visible keys are joined; nulls are left out', () async {
    await dio.get<Object?>(
      '/markets',
      queryParameters: <String, Object?>{
        'status': <String>['open', 'closed'],
        'cursor': null,
      },
    );

    expect(
      logger.messagesAt(LogLevel.debug).first,
      '→ GET /markets?status=open,closed',
    );
  });

  test('no query, or only nulls, logs the bare path', () async {
    await dio.get<Object?>('/me');
    await dio.get<Object?>(
      '/config',
      queryParameters: <String, Object?>{'cursor': null},
    );

    expect(logger.messagesAt(LogLevel.debug), <String>[
      '→ GET /me',
      '← 200 GET /me 123ms',
      '→ GET /config',
      '← 200 GET /config 123ms',
    ]);
  });

  test('a malformed query is masked whole and never throws', () async {
    for (final path in <String>[
      '/markets?q=%E0%A4%A', // truncated escape: ArgumentError
      '/markets?q=%ZZ', // not hex: ArgumentError
      '/markets?q=%E0%A4', // bad UTF-8: FormatException
    ]) {
      logger.records.clear();
      try {
        await dio.get<Object?>(path);
      } on DioException {
        // Dio may refuse the URL itself; only the log line matters here.
      }

      expect(
        logger.messagesAt(LogLevel.debug).first,
        '→ GET /markets?query=$_mask',
        reason: path,
      );
    }
  });

  test('an error response logs its status', () async {
    adapter.handler = (_) {
      now = now.add(const Duration(milliseconds: 40));
      return FakeHttpAdapter.json(503, const <String, Object?>{});
    };

    await expectLater(
      dio.get<Object?>('/markets'),
      throwsA(isA<DioException>()),
    );

    expect(logger.messagesAt(LogLevel.debug).last, '✕ 503 GET /markets 40ms');
  });

  test('a transport error logs its type', () async {
    adapter.handler = (options) => throw DioException.connectionError(
      requestOptions: options,
      reason: 'offline',
    );

    await expectLater(
      dio.get<Object?>('/markets'),
      throwsA(isA<DioException>()),
    );

    expect(
      logger.messagesAt(LogLevel.debug).last,
      '✕ connectionError GET /markets 0ms',
    );
  });

  test('never logs headers or bodies', () async {
    adapter.handler = (_) => FakeHttpAdapter.json(200, <String, Object?>{
      'accessToken': 'mock-access-token-9',
      'email': 'reply.person@example.com',
    });

    await dio.post<Object?>(
      '/auth/otp/verify',
      data: <String, Object?>{
        'email': 'sample.trader@example.com',
        'otp': '493817',
      },
      options: Options(
        headers: <String, Object?>{
          'Authorization': 'Bearer secret-token-123',
          'X-Firebase-AppCheck': 'app-check-secret',
        },
      ),
    );

    final everything = logger.lines.join('\n');
    for (final secret in <String>[
      'secret-token-123',
      'app-check-secret',
      'sample.trader@example.com',
      '493817',
      'mock-access-token-9',
      'reply.person@example.com',
      'Authorization',
      'AppCheck',
    ]) {
      expect(everything, isNot(contains(secret)), reason: secret);
    }
  });

  test('without a start time the duration is 0 ms', () {
    final interceptor = RedactingLogInterceptor(logger: logger)
      ..onResponse(
        Response<Object?>(
          requestOptions: RequestOptions(path: '/me'),
          statusCode: 204,
        ),
        ResponseInterceptorHandler(),
      );

    expect(interceptor, isA<Interceptor>());
    expect(logger.messagesAt(LogLevel.debug), <String>['← 204 GET /me 0ms']);
  });

  test('only category, status and range are shown', () {
    expect(RedactingLogInterceptor.visibleQueryKeys, <String>{
      'category',
      'status',
      'range',
    });
  });
}

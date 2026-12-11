import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

typedef AdapterHandler = FutureOr<ResponseBody> Function(
  RequestOptions options,
);

/// A Dio [HttpClientAdapter] that never touches the network. It records each
/// request as it would leave the device (after every request interceptor)
/// and answers with [handler]. A handler may throw a [DioException] to act
/// like a transport failure.
class FakeHttpAdapter implements HttpClientAdapter {
  FakeHttpAdapter([AdapterHandler? handler])
    : handler = handler ?? ((_) => json(200, const <String, Object?>{}));

  /// Answers [responses] in order, then repeats the last one.
  factory FakeHttpAdapter.sequence(List<AdapterHandler> responses) {
    var index = 0;
    return FakeHttpAdapter((options) {
      final next = responses[index < responses.length ? index : index - 1];
      if (index < responses.length) index++;
      return next(options);
    });
  }

  AdapterHandler handler;

  final List<RequestOptions> requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return await handler(options);
  }

  @override
  void close({bool force = false}) {}

  static ResponseBody json(
    int status,
    Object? body, {
    Map<String, List<String>> headers = const <String, List<String>>{},
  }) => ResponseBody.fromString(
    jsonEncode(body),
    status,
    headers: <String, List<String>>{
      Headers.contentTypeHeader: <String>[Headers.jsonContentType],
      ...headers,
    },
  );

  static ResponseBody text(
    int status,
    String body, {
    String contentType = 'text/html; charset=utf-8',
  }) => ResponseBody.fromString(
    body,
    status,
    headers: <String, List<String>>{
      Headers.contentTypeHeader: <String>[contentType],
    },
  );

  static ResponseBody empty(int status) => ResponseBody.fromBytes(
    const <int>[],
    status,
    headers: <String, List<String>>{
      Headers.contentTypeHeader: <String>[Headers.jsonContentType],
    },
  );

  static Never fail(RequestOptions options, DioExceptionType type) =>
      throw DioException(requestOptions: options, type: type);
}

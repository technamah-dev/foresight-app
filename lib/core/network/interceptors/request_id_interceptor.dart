import 'package:dio/dio.dart';
import 'package:foresight/core/network/api_client.dart';
import 'package:uuid/uuid.dart';

/// Sets `X-Request-Id` to a fresh UUID v4 unless the request already has one,
/// so a retried request keeps the id of its first attempt.
final class RequestIdInterceptor extends Interceptor {
  RequestIdInterceptor({Uuid uuid = const Uuid()}) : _uuid = uuid;

  final Uuid _uuid;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final existing = options.headers[ApiHeaders.requestId];
    if (existing is! String || existing.isEmpty) {
      options.headers[ApiHeaders.requestId] = _uuid.v4();
    }
    handler.next(options);
  }
}

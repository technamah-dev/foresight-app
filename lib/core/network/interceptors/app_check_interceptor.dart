import 'package:dio/dio.dart';
import 'package:foresight/core/network/api_client.dart';
import 'package:foresight/core/security/app_check_service.dart';

/// Attaches the Firebase App Check token as `X-Firebase-AppCheck`. Without a
/// token the request goes out without the header; the backend decides what
/// to do. Never waits longer than [AppCheckService.getToken] allows (5 s).
/// Never logs the token.
final class AppCheckInterceptor extends Interceptor {
  AppCheckInterceptor(this._appCheck);

  final AppCheckService _appCheck;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    String? token;
    try {
      token = await _appCheck.getToken();
    } on Object {
      // The contract says getToken never throws; stay safe if one does.
      token = null;
    }
    if (token != null && token.isNotEmpty) {
      options.headers[ApiHeaders.appCheck] = token;
    }
    handler.next(options);
  }
}

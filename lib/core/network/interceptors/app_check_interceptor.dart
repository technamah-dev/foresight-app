import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:foresight/core/errors/app_exception.dart';
import 'package:foresight/core/network/api_client.dart';
import 'package:foresight/core/security/app_check_service.dart';

/// Attaches the Firebase App Check token as `X-Firebase-AppCheck`. Without a
/// token release requests fail locally. Development can use monitor mode.
/// Never waits longer than [AppCheckService.getToken] allows (5 s).
/// Never logs the token.
final class AppCheckInterceptor extends Interceptor {
  AppCheckInterceptor(this._appCheck, {this._requireToken = kReleaseMode});

  final bool _requireToken;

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
    options.headers.remove(ApiHeaders.appCheck);
    if (token != null && token.trim().isNotEmpty) {
      options.headers[ApiHeaders.appCheck] = token;
    } else if (_requireToken) {
      handler.reject(
        DioException(
          requestOptions: options,
          error: const IntegrityException(),
        ),
      );
      return;
    }
    handler.next(options);
  }
}

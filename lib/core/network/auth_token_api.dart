import 'package:dio/dio.dart';
import 'package:foresight/core/errors/app_exception.dart';
import 'package:foresight/core/network/api_client.dart';
import 'package:foresight/core/network/api_endpoints.dart';
import 'package:foresight/core/services/session_service.dart';

/// The token endpoints, over the auth Dio (`DioFactory.createAuthDio`), which
/// has no auth interceptor: these calls never carry an access token, and a
/// 401 here must not trigger another refresh.
final class DioAuthTokenApi implements AuthTokenApi {
  DioAuthTokenApi(Dio authDio, {DateTime Function()? now})
    : _client = DioApiClient(authDio),
      _now = now ?? DateTime.now;

  final ApiClient _client;
  final DateTime Function() _now;

  @override
  Future<AuthTokens> refresh(String refreshToken) async {
    final body = await _client.post(
      ApiEndpoints.refresh,
      body: <String, Object?>{'refreshToken': refreshToken},
      authenticated: false,
    );
    if (body is! Map<String, Object?>) throw const UnknownException();
    try {
      return AuthTokens.fromJson(body, receivedAt: _now());
    } on FormatException {
      throw const UnknownException();
    }
  }

  @override
  Future<void> logout({
    required String refreshToken,
    required bool allDevices,
  }) async {
    await _client.post(
      allDevices ? ApiEndpoints.logoutAll : ApiEndpoints.logout,
      body: <String, Object?>{'refreshToken': refreshToken},
      authenticated: false,
    );
  }
}

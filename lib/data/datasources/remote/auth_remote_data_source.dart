import 'package:foresight/core/network/api_client.dart';
import 'package:foresight/core/network/api_endpoints.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:foresight/data/models/json_reader.dart';
import 'package:foresight/data/models/otp_challenge.dart';

/// Sign-in by one-time code. Both calls go without an access token. Throws
/// `AppException` from the client, or `FormatException` for a bad answer.
final class AuthRemoteDataSource {
  AuthRemoteDataSource({required this._api, DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final ApiClient _api;
  final DateTime Function() _now;

  Future<OtpChallenge> requestOtp(OtpDestination destination) async {
    final json = await _api.post(
      ApiEndpoints.otpRequest,
      body: destination.toJson(),
      authenticated: false,
    );
    return OtpChallenge.fromJson(destination, json);
  }

  Future<({AuthTokens tokens, bool isNewUser})> verifyOtp(
    OtpDestination destination,
    String code,
  ) async {
    final receivedAt = _now();
    final json = await _api.post(
      ApiEndpoints.otpVerify,
      body: <String, Object?>{...destination.toJson(), 'code': code},
      authenticated: false,
    );
    final reader = JsonReader.of(json, 'otp verify');
    return (
      tokens: AuthTokens.fromJson(<String, Object?>{
        'accessToken': reader['accessToken'],
        'refreshToken': reader['refreshToken'],
        'expiresIn': reader['expiresIn'],
      }, receivedAt: receivedAt),
      isNewUser: reader.optional<bool>('isNewUser') ?? false,
    );
  }
}

import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/models/otp_challenge.dart';

/// Sign-in by one-time code. Sign-in and sign-up are one flow: the server
/// says whether the account is new.
abstract interface class AuthRepository {
  /// Sends a code to [destination].
  Future<Result<OtpChallenge>> requestOtp(OtpDestination destination);

  /// Checks [code] and signs the session in. The value is true when the
  /// account is new. A wrong or expired code is a `ValidationFailure`.
  Future<Result<bool>> verifyOtp(OtpDestination destination, String code);
}

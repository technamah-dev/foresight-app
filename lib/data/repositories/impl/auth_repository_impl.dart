import 'package:foresight/core/errors/error_mapper.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:foresight/core/utils/logger.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/datasources/remote/auth_remote_data_source.dart';
import 'package:foresight/data/models/otp_challenge.dart';
import 'package:foresight/data/repositories/auth_repository.dart';

final class AuthRepositoryImpl implements AuthRepository {
  const AuthRepositoryImpl({
    required this._remote,
    required this._session,
    this._logger = const SilentLogger(),
  });

  final AuthRemoteDataSource _remote;
  final SessionManager _session;
  final AppLogger _logger;

  @override
  Future<Result<OtpChallenge>> requestOtp(OtpDestination destination) =>
      ErrorMapper.guard(() => _remote.requestOtp(destination), logger: _logger);

  @override
  Future<Result<bool>> verifyOtp(OtpDestination destination, String code) =>
      ErrorMapper.guard(() async {
        final verified = await _remote.verifyOtp(destination, code);
        await _session.signIn(verified.tokens);
        return verified.isNewUser;
      }, logger: _logger);
}

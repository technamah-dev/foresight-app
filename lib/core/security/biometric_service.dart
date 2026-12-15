import 'package:foresight/core/utils/logger.dart';
import 'package:get/get.dart';
import 'package:local_auth/local_auth.dart';

/// Why the user is asked to authenticate. Each value has a translation key
/// for the system prompt.
enum BiometricReason {
  unlockApp('biometric.reason.unlock_app'),
  sensitiveAction('biometric.reason.sensitive_action');

  BiometricReason(this.messageKey);

  final String messageKey;
}

enum BiometricResult {
  success,

  /// The user or the system dismissed the prompt.
  cancelled,

  /// No biometric hardware and no device passcode.
  unavailable,

  /// Too many failed attempts; the device must be unlocked first.
  lockedOut,

  /// Any other error.
  failed,
}

/// Biometrics with device-passcode fallback (`local_auth`).
abstract interface class BiometricService {
  /// True when biometrics or a passcode can be used. Null means the
  /// platform check failed, which must never disable an existing lock.
  Future<bool?> isAvailable();

  /// Never throws.
  Future<BiometricResult> authenticate(BiometricReason reason);
}

final class LocalAuthBiometricService implements BiometricService {
  LocalAuthBiometricService({
    LocalAuthentication? auth,
    this._logger = const SilentLogger(),
    String Function(String key)? translate,
  }) : _auth = auth ?? LocalAuthentication(),
       _translate = translate ?? _getTranslate;

  final LocalAuthentication _auth;
  final AppLogger _logger;
  final String Function(String key) _translate;

  static String _getTranslate(String key) => key.tr;

  @override
  Future<bool?> isAvailable() async {
    try {
      // True when biometrics or a device passcode exist.
      return await _auth.isDeviceSupported();
    } on Object catch (error) {
      _logger.warning('biometric availability failed: ${error.runtimeType}');
      return null;
    }
  }

  @override
  Future<BiometricResult> authenticate(BiometricReason reason) async {
    try {
      final ok = await _auth.authenticate(
        localizedReason: _translate(reason.messageKey),
        // The device passcode is the fallback.
        // ignore: avoid_redundant_argument_values
        biometricOnly: false,
        persistAcrossBackgrounding: true,
      );
      return ok ? BiometricResult.success : BiometricResult.cancelled;
    } on LocalAuthException catch (error) {
      final result = _fromCode(error.code);
      _logger.info('biometric prompt ended: ${error.code.name}');
      return result;
    } on Object catch (error) {
      _logger.warning('biometric prompt failed: ${error.runtimeType}');
      return BiometricResult.failed;
    }
  }

  static BiometricResult _fromCode(LocalAuthExceptionCode code) {
    switch (code) {
      case LocalAuthExceptionCode.userCanceled:
      case LocalAuthExceptionCode.systemCanceled:
      case LocalAuthExceptionCode.timeout:
      case LocalAuthExceptionCode.uiUnavailable:
      case LocalAuthExceptionCode.authInProgress:
        return BiometricResult.cancelled;
      // With biometricOnly false, these mean no passcode either.
      case LocalAuthExceptionCode.noCredentialsSet:
      case LocalAuthExceptionCode.noBiometricHardware:
      case LocalAuthExceptionCode.noBiometricsEnrolled:
        return BiometricResult.unavailable;
      case LocalAuthExceptionCode.temporaryLockout:
      case LocalAuthExceptionCode.biometricLockout:
        return BiometricResult.lockedOut;
      // The plugin may add codes without a major version.
      // ignore: no_default_cases
      default:
        return BiometricResult.failed;
    }
  }
}

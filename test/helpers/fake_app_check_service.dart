import 'package:foresight/core/security/app_check_service.dart';

/// App Check for tests: settable status and token, counts calls.
class FakeAppCheckService implements AppCheckService {
  FakeAppCheckService({this.status = AppCheckStatus.disabled, this.token});

  @override
  AppCheckStatus status;

  /// Returned by [getToken].
  String? token;

  int activateCalls = 0;
  int getTokenCalls = 0;

  @override
  Future<void> activate() async => activateCalls++;

  @override
  Future<String?> getToken() async {
    getTokenCalls++;
    return token;
  }
}

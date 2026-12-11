import 'package:foresight/core/security/screen_protection_service.dart';

/// Counts acquire and release calls; protected while the balance is positive.
class FakeScreenProtectionService implements ScreenProtectionService {
  int acquireCalls = 0;
  int releaseCalls = 0;

  @override
  bool get isProtected => acquireCalls > releaseCalls;

  @override
  Future<void> acquire() async => acquireCalls++;

  @override
  Future<void> release() async {
    if (isProtected) releaseCalls++;
  }
}

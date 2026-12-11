import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/services/session_service.dart';

void main() {
  group('SignedOutSessionService', () {
    const SessionService session = SignedOutSessionService();

    test('is not authenticated', () {
      expect(session.isAuthenticated, isFalse);
    });

    test('has not accepted the disclosures', () {
      expect(session.hasAcceptedCurrentDisclosures, isFalse);
    });

    test('is not eligible for real money', () {
      expect(session.isRealMoneyEligible, isFalse);
    });

    test('is not Pro', () {
      expect(session.isPro, isFalse);
    });
  });
}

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

  group('AuthTokens.fromJson', () {
    final receivedAt = DateTime.utc(2026, 12, 11, 9);
    Map<String, Object?> valid() => <String, Object?>{
      'accessToken': 'access-1',
      'refreshToken': 'refresh-1',
      'expiresIn': 900,
    };

    test('reads the tokens and computes the UTC expiry', () {
      final tokens = AuthTokens.fromJson(valid(), receivedAt: receivedAt);

      expect(tokens.accessToken, 'access-1');
      expect(tokens.refreshToken, 'refresh-1');
      expect(tokens.accessTokenExpiresAt, DateTime.utc(2026, 12, 11, 9, 15));
      expect(tokens.accessTokenExpiresAt.isUtc, isTrue);
    });

    test('a local receivedAt still gives a UTC expiry', () {
      final local = DateTime(2026, 12, 11, 9);
      final tokens = AuthTokens.fromJson(valid(), receivedAt: local);

      expect(tokens.accessTokenExpiresAt.isUtc, isTrue);
      expect(
        tokens.accessTokenExpiresAt,
        local.toUtc().add(const Duration(seconds: 900)),
      );
    });

    for (final field in <String>['accessToken', 'refreshToken', 'expiresIn']) {
      test('a missing $field throws FormatException', () {
        final json = valid()..remove(field);
        expect(
          () => AuthTokens.fromJson(json, receivedAt: receivedAt),
          throwsFormatException,
        );
      });
    }

    final wrong = <String, List<Object?>>{
      'accessToken': <Object?>[42, '', null],
      'refreshToken': <Object?>[42, '', null],
      'expiresIn': <Object?>['900', 900.0, 0, -1, null],
    };
    for (final MapEntry(key: field, value: values) in wrong.entries) {
      for (final value in values) {
        test('$field = ${value is String ? "'$value'" : value} throws '
            'FormatException', () {
          final json = valid()..[field] = value;
          expect(
            () => AuthTokens.fromJson(json, receivedAt: receivedAt),
            throwsFormatException,
          );
        });
      }
    }

    test('toString never prints a token', () {
      final tokens = AuthTokens.fromJson(valid(), receivedAt: receivedAt);

      expect(tokens.toString(), 'AuthTokens(<redacted>)');
      expect('$tokens', isNot(contains('access-1')));
      expect('$tokens', isNot(contains('refresh-1')));
    });
  });
}

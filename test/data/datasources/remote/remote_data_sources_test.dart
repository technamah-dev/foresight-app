import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/network/api_endpoints.dart';
import 'package:foresight/data/datasources/remote/account_remote_data_source.dart';
import 'package:foresight/data/datasources/remote/auth_remote_data_source.dart';
import 'package:foresight/data/datasources/remote/config_remote_data_source.dart';
import 'package:foresight/data/datasources/remote/eligibility_remote_data_source.dart';
import 'package:foresight/data/models/otp_challenge.dart';

import '../../../helpers/recording_api_client.dart';

void main() {
  const phone = OtpDestination.phone('+919876543210');
  late RecordingApiClient api;

  setUp(() => api = RecordingApiClient());

  group('AuthRemoteDataSource', () {
    final now = DateTime.utc(2026, 12, 12, 9);
    late AuthRemoteDataSource source;

    setUp(() => source = AuthRemoteDataSource(api: api, now: () => now));

    test('requests a code without an access token', () async {
      api.respond = (_) => <String, Object?>{'resendAfterSeconds': 45};

      final challenge = await source.requestOtp(phone);

      expect(api.calls.single.method, 'POST');
      expect(api.calls.single.path, ApiEndpoints.otpRequest);
      expect(api.calls.single.authenticated, isFalse);
      expect(api.calls.single.body, <String, Object?>{
        'channel': 'phone',
        'destination': '+919876543210',
      });
      expect(challenge.destination, phone);
      expect(challenge.resendAfter, const Duration(seconds: 45));
    });

    test('verifies a code and reads the tokens', () async {
      api.respond = (_) => <String, Object?>{
        'accessToken': 'a',
        'refreshToken': 'r',
        'expiresIn': 900,
        'isNewUser': false,
      };

      final verified = await source.verifyOtp(
        const OtpDestination.email('trader@example.com'),
        '123456',
      );

      expect(api.calls.single.path, ApiEndpoints.otpVerify);
      expect(api.calls.single.authenticated, isFalse);
      expect(api.calls.single.body, <String, Object?>{
        'channel': 'email',
        'destination': 'trader@example.com',
        'code': '123456',
      });
      expect(verified.tokens.accessToken, 'a');
      expect(verified.tokens.refreshToken, 'r');
      expect(
        verified.tokens.accessTokenExpiresAt,
        now.add(const Duration(seconds: 900)),
      );
      expect(verified.isNewUser, isFalse);
    });

    test('a missing isNewUser means an existing account', () async {
      api.respond = (_) => <String, Object?>{
        'accessToken': 'a',
        'refreshToken': 'r',
        'expiresIn': 900,
      };

      expect((await source.verifyOtp(phone, '123456')).isNewUser, isFalse);
    });

    test('rejects an answer without usable tokens', () async {
      for (final answer in <Object?>[
        null,
        <String, Object?>{'accessToken': 'a', 'expiresIn': 900},
        <String, Object?>{
          'accessToken': 'a',
          'refreshToken': 'r',
          'expiresIn': 0,
        },
        <String, Object?>{
          'accessToken': 'a',
          'refreshToken': 'r',
          'expiresIn': 900,
          'isNewUser': 'yes',
        },
      ]) {
        api.respond = (_) => answer;
        await expectLater(
          source.verifyOtp(phone, '123456'),
          throwsFormatException,
          reason: '$answer',
        );
      }
    });

    test('defaults to the wall clock', () async {
      api.respond = (_) => <String, Object?>{
        'accessToken': 'a',
        'refreshToken': 'r',
        'expiresIn': 60,
      };
      final before = DateTime.now();

      final verified = await AuthRemoteDataSource(api: api)
          .verifyOtp(phone, '123456');

      expect(
        verified.tokens.accessTokenExpiresAt.isBefore(
          before.add(const Duration(seconds: 60)),
        ),
        isFalse,
      );
    });
  });

  group('AccountRemoteDataSource', () {
    late AccountRemoteDataSource source;

    setUp(() => source = AccountRemoteDataSource(api));

    test(
      'session controls send no identifiers and validate confirmation',
      () async {
        api.respond = (call) => {'otherSessions': call.method == 'GET' ? 2 : 0};
        expect(await source.otherSessions(), 2);
        await source.endOtherSessions();
        expect(api.calls.map((c) => c.method), ['GET', 'DELETE']);
        for (final call in api.calls) {
          expect(call.authenticated, isTrue);
          expect(call.path, '/me/sessions/others');
          expect(call.body, isNull);
          expect(call.query, isEmpty);
        }
        for (final invalid in [null, '1', -1]) {
          api.respond = (_) => {'otherSessions': invalid};
          await expectLater(source.otherSessions(), throwsFormatException);
        }
        api.respond = (_) => {'otherSessions': 1};
        await expectLater(source.endOtherSessions(), throwsFormatException);
      },
    );

    test('reads the account with the access token', () async {
      api.respond = (_) => <String, Object?>{
        'id': 'usr_test',
        'region': 'IN',
        'isPro': true,
        'disclosures': <String, Object?>{'currentVersion': 'v1'},
      };

      final account = await source.me();

      expect(api.calls.single.method, 'GET');
      expect(api.calls.single.path, ApiEndpoints.me);
      expect(api.calls.single.authenticated, isTrue);
      expect(account.isPro, isTrue);
    });

    test('sends the date of birth as a calendar date', () async {
      await source.setDateOfBirth(DateTime(2008, 6, 5, 23, 59));
      await source.setDateOfBirth(DateTime(987, 1, 2));

      expect(api.calls.map((call) => call.method), <String>['PATCH', 'PATCH']);
      expect(api.calls.first.path, ApiEndpoints.me);
      expect(api.calls.first.body, <String, Object?>{
        'dateOfBirth': '2008-06-05',
      });
      expect(api.calls.last.body, <String, Object?>{
        'dateOfBirth': '0987-01-02',
      });
    });

    test('asks to be told about real money', () async {
      await source.requestRealMoneyNotification();

      expect(api.calls.single.method, 'PATCH');
      expect(api.calls.single.path, ApiEndpoints.me);
      expect(api.calls.single.body, <String, Object?>{'notifyRealMoney': true});
    });

    test('accepts the disclosures by version only', () async {
      api.respond = (_) => <String, Object?>{
        'disclosures': <String, Object?>{
          'currentVersion': 'v2',
          'acceptedVersion': 'v2',
          'acceptedAt': '2026-12-12T09:00:00Z',
        },
      };

      final disclosures = await source.acceptDisclosures('v2');

      expect(api.calls.single.method, 'POST');
      expect(api.calls.single.path, ApiEndpoints.consents);
      expect(api.calls.single.body, <String, Object?>{
        'kind': 'risk_disclosure',
        'version': 'v2',
      });
      expect(disclosures.acceptedCurrent, isTrue);
    });

    test('rejects a consent answer without disclosures', () async {
      api.respond = (_) => <String, Object?>{};

      await expectLater(source.acceptDisclosures('v2'), throwsFormatException);
    });

    test('deletes the account', () async {
      await source.deleteAccount('123456');

      expect(api.calls.single.method, 'DELETE');
      expect(api.calls.single.path, ApiEndpoints.me);
      expect(api.calls.single.authenticated, isTrue);
    });
  });

  test('EligibilityRemoteDataSource posts an empty check', () async {
    api.respond = (_) => <String, Object?>{
      'practiceAllowed': false,
      'realMoneyAllowed': false,
    };

    final eligibility = await EligibilityRemoteDataSource(api).check();

    expect(api.calls.single.method, 'POST');
    expect(api.calls.single.path, ApiEndpoints.eligibilityCheck);
    expect(api.calls.single.body, <String, Object?>{});
    expect(api.calls.single.authenticated, isTrue);
    expect(eligibility.practiceAllowed, isFalse);
  });

  test('ConfigRemoteDataSource loads without an access token', () async {
    api.respond = (_) => <String, Object?>{
      'featureFlags': <String, Object?>{},
      'disclosures': <String, Object?>{
        'version': 'v1',
        'howContractsWork': 'How',
        'riskDisclosure': 'Risk',
      },
    };

    final config = await ConfigRemoteDataSource(api).load();

    expect(api.calls.single.method, 'GET');
    expect(api.calls.single.path, ApiEndpoints.config);
    expect(api.calls.single.authenticated, isFalse);
    expect(config.disclosures.version, 'v1');
  });

  test('errors from the client pass through unchanged', () async {
    final error = StateError('down');
    api.respond = (_) => throw error;

    await expectLater(
      EligibilityRemoteDataSource(api).check(),
      throwsA(same(error)),
    );
  });
}

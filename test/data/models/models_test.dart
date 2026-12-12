import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/data/models/account.dart';
import 'package:foresight/data/models/app_config.dart';
import 'package:foresight/data/models/eligibility.dart';
import 'package:foresight/data/models/json_reader.dart';
import 'package:foresight/data/models/otp_challenge.dart';

Matcher _formatError(String field) => throwsA(
  isA<FormatException>().having((e) => e.message, 'message', contains(field)),
);

void main() {
  group('JsonReader', () {
    final reader = JsonReader.of(<String, Object?>{
      'name': 'a',
      'count': 2,
      'nothing': null,
      'nested': <String, Object?>{'ok': true},
      'when': '2026-12-12T09:00:00+05:30',
      'bad_when': 'yesterday',
      'tags': <Object?>['x', 'y'],
      'mixed': <Object?>['x', 1],
    }, 'thing');

    test('reads required and optional values by type', () {
      expect(reader.required<String>('name'), 'a');
      expect(reader.required<int>('count'), 2);
      expect(reader.optional<String>('nothing'), isNull);
      expect(reader.optional<String>('missing'), isNull);
      expect(reader.optional<int>('count'), 2);
      expect(reader['count'], 2);
      expect(reader.object('nested').required<bool>('ok'), isTrue);
    });

    test('names the field, never the value, when it is wrong', () {
      expect(() => reader.required<String>('missing'), _formatError('missing'));
      expect(() => reader.required<String>('count'), _formatError('count'));
      expect(() => reader.optional<bool>('name'), _formatError('name'));
      expect(() => reader.object('name'), _formatError('name'));
      expect(
        () => JsonReader.of(<Object?>[], 'thing'),
        _formatError('thing is not an object'),
      );
      try {
        reader.required<int>('name');
      } on FormatException catch (error) {
        expect(error.message, isNot(contains('a ')));
        expect(error.source, isNull);
      }
    });

    test('reads timestamps as UTC', () {
      expect(
        reader.optionalTimestamp('when'),
        DateTime.utc(2026, 12, 12, 3, 30),
      );
      expect(reader.optionalTimestamp('nothing'), isNull);
      expect(
        () => reader.optionalTimestamp('bad_when'),
        _formatError('bad_when'),
      );
      expect(() => reader.optionalTimestamp('count'), _formatError('count'));
    });

    test('reads lists of strings, missing as empty', () {
      expect(reader.strings('tags'), <String>['x', 'y']);
      expect(reader.strings('missing'), isEmpty);
      expect(() => reader.strings('mixed'), _formatError('mixed'));
      expect(() => reader.strings('name'), _formatError('name'));
      expect(() => reader.strings('tags').add('z'), throwsUnsupportedError);
    });
  });

  group('OtpDestination', () {
    const phone = OtpDestination.phone('+919876543210');
    const email = OtpDestination.email('trader@example.com');

    test('sends the channel and the value', () {
      expect(phone.toJson(), <String, Object?>{
        'channel': 'phone',
        'destination': '+919876543210',
      });
      expect(email.toJson(), <String, Object?>{
        'channel': 'email',
        'destination': 'trader@example.com',
      });
    });

    test('masks the value for the screen', () {
      expect(phone.masked, '•••• 3210');
      expect(const OtpDestination.phone('+123').masked, '+123');
      expect(email.masked, 't•••@example.com');
      expect(const OtpDestination.email('@x.com').masked, '•••');
      expect(const OtpDestination.email('nobody').masked, '•••');
    });

    test('never shows the value in toString', () {
      expect(phone.toString(), 'OtpDestination(phone)');
      expect(email.toString(), isNot(contains('trader')));
    });

    test('compares by channel and value', () {
      expect(phone, const OtpDestination.phone('+919876543210'));
      expect(
        phone.hashCode,
        const OtpDestination.phone('+919876543210').hashCode,
      );
      expect(phone, isNot(const OtpDestination.email('+919876543210')));
      expect(phone, isNot(const OtpDestination.phone('+919876543211')));
    });
  });

  group('OtpChallenge', () {
    const destination = OtpDestination.phone('+919876543210');

    test('reads the resend delay', () {
      final challenge = OtpChallenge.fromJson(destination, <String, Object?>{
        'resendAfterSeconds': 30,
      });

      expect(challenge.destination, destination);
      expect(challenge.resendAfter, const Duration(seconds: 30));
    });

    test('rejects a missing, mistyped or negative delay', () {
      for (final json in <Object?>[
        null,
        <String, Object?>{},
        <String, Object?>{'resendAfterSeconds': '30'},
        <String, Object?>{'resendAfterSeconds': -1},
      ]) {
        expect(
          () => OtpChallenge.fromJson(destination, json),
          throwsFormatException,
          reason: '$json',
        );
      }
    });
  });

  group('Account', () {
    Map<String, Object?> json({
      Object? accepted = 'v1',
      Object? isPro = true,
    }) => <String, Object?>{
      'id': 'usr_1',
      'email': 'someone@example.com',
      'isPro': isPro,
      'disclosures': <String, Object?>{
        'currentVersion': 'v1',
        'acceptedVersion': accepted,
        'acceptedAt': accepted == null ? null : '2026-12-12T09:00:00Z',
      },
    };

    test('reads Pro and the disclosures', () {
      final account = Account.fromJson(json());

      expect(account.isPro, isTrue);
      expect(account.disclosures.currentVersion, 'v1');
      expect(account.disclosures.acceptedVersion, 'v1');
      expect(account.disclosures.acceptedAt, DateTime.utc(2026, 12, 12, 9));
      expect(account.disclosures.acceptedCurrent, isTrue);
    });

    test('an older or missing acceptance is not current', () {
      expect(
        Account.fromJson(json(accepted: 'v0')).disclosures.acceptedCurrent,
        isFalse,
      );
      final none = Account.fromJson(json(accepted: null)).disclosures;
      expect(none.acceptedCurrent, isFalse);
      expect(none.acceptedAt, isNull);
    });

    test('copyWith replaces the disclosures only', () {
      final account = Account.fromJson(json(accepted: null));
      const accepted = Disclosures(currentVersion: 'v1', acceptedVersion: 'v1');

      final copy = account.copyWith(disclosures: accepted);

      expect(copy.isPro, isTrue);
      expect(copy.disclosures, same(accepted));
      expect(account.copyWith().disclosures, same(account.disclosures));
    });

    test('rejects a malformed account', () {
      expect(() => Account.fromJson(json(isPro: 'yes')), throwsFormatException);
      expect(
        () => Account.fromJson(<String, Object?>{'isPro': false}),
        throwsFormatException,
      );
      expect(
        () => Account.fromJson(<String, Object?>{
          'isPro': false,
          'disclosures': <String, Object?>{'currentVersion': 3},
        }),
        throwsFormatException,
      );
    });
  });

  group('Eligibility', () {
    test('reads the answer, with the default minimum age', () {
      final eligibility = Eligibility.fromJson(<String, Object?>{
        'practiceAllowed': true,
        'realMoneyAllowed': false,
        'region': 'IN',
        'reasons': <Object?>['real_money_not_available_in_region'],
      });

      expect(eligibility.practiceAllowed, isTrue);
      expect(eligibility.realMoneyAllowed, isFalse);
      expect(eligibility.minimumAge, 18);
      expect(eligibility.reasons, <String>[
        'real_money_not_available_in_region',
      ]);
    });

    test('reads a higher minimum age within the range', () {
      Eligibility read(int age) => Eligibility.fromJson(<String, Object?>{
        'practiceAllowed': true,
        'realMoneyAllowed': true,
        'minimumAge': age,
      });

      expect(read(21).minimumAge, 21);
      expect(read(25).minimumAge, 25);
      expect(() => read(17), throwsFormatException);
      expect(() => read(26), throwsFormatException);
    });

    test('rejects missing decisions', () {
      expect(
        () => Eligibility.fromJson(<String, Object?>{'practiceAllowed': true}),
        throwsFormatException,
      );
      expect(() => Eligibility.fromJson('no'), throwsFormatException);
    });
  });

  group('AppConfig', () {
    Map<String, Object?> json({Object? flags}) => <String, Object?>{
      'featureFlags': flags ?? <String, Object?>{'realMoneyTrading': true},
      'minAppVersion': '0.1.0',
      'disclosures': <String, Object?>{
        'version': 'v1',
        'howContractsWork': 'How',
        'riskDisclosure': 'Risk',
      },
    };

    test('reads the flags and the legal texts', () {
      final config = AppConfig.fromJson(json());

      expect(config.featureFlags.realMoneyTrading, isTrue);
      expect(config.disclosures.version, 'v1');
      expect(config.disclosures.howContractsWork, 'How');
      expect(config.disclosures.riskDisclosure, 'Risk');
    });

    test('a missing flag is off', () {
      final flags = AppConfig.fromJson(json(flags: <String, Object?>{}))
          .featureFlags;

      expect(flags.realMoneyTrading, isFalse);
      expect(flags.marketSort, isFalse);
    });

    test('reads the market sort flag and the attribution text', () {
      final config = AppConfig.fromJson(
        json(flags: <String, Object?>{'marketSort': true})
          ..['attributionText'] = 'Data source text',
      );

      expect(config.featureFlags.marketSort, isTrue);
      expect(config.attributionText, 'Data source text');
      expect(AppConfig.fromJson(json()).attributionText, isNull);
      expect(
        () => AppConfig.fromJson(json()..['attributionText'] = 1),
        throwsFormatException,
      );
    });

    test('rejects missing legal texts or flags', () {
      final noTexts = json()..remove('disclosures');
      final noFlags = json()..remove('featureFlags');
      final badText = json()
        ..['disclosures'] = <String, Object?>{'version': 'v1'};

      expect(() => AppConfig.fromJson(noTexts), throwsFormatException);
      expect(() => AppConfig.fromJson(noFlags), throwsFormatException);
      expect(() => AppConfig.fromJson(badText), throwsFormatException);
    });
  });
}

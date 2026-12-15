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
    test('list reads each item, and only from a list', () {
      const reader = JsonReader(<String, Object?>{
        'items': <Object?>[1, 2],
        'text': 'x',
      });

      expect(reader.list('items', (item) => (item! as int) * 10), <int>[
        10,
        20,
      ]);
      expect(() => reader.list('text', (item) => item), throwsFormatException);
      expect(
        () => reader.list('missing', (item) => item),
        throwsFormatException,
      );
    });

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
      'displayName': null,
      'email': 'someone@example.com',
      'phone': null,
      'region': 'IN',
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

    test('reads who the user is, for Profile', () {
      final account = Account.fromJson(
        json()
          ..['displayName'] = 'Sample Trader'
          ..['phone'] = '[sample phone]',
      );

      expect(account.id, 'usr_1');
      expect(account.displayName, 'Sample Trader');
      expect(account.email, 'someone@example.com');
      expect(account.phone, '[sample phone]');
      expect(account.region, 'IN');
      expect(Account.fromJson(json()).displayName, isNull);
    });

    test('copyWith replaces the disclosures or the name, nothing else', () {
      final account = Account.fromJson(json(accepted: null));
      const accepted = Disclosures(currentVersion: 'v1', acceptedVersion: 'v1');

      final copy = account.copyWith(disclosures: accepted);
      final named = account.copyWith(displayName: 'Sample Name');

      expect(copy.isPro, isTrue);
      expect(copy.disclosures, same(accepted));
      expect(copy.id, account.id);
      expect(copy.email, account.email);
      expect(copy.region, account.region);
      expect(account.copyWith().disclosures, same(account.disclosures));
      expect(named.displayName, 'Sample Name');
      expect(named.disclosures, same(account.disclosures));
      expect(named.copyWith().displayName, 'Sample Name');
    });

    test('rejects a malformed account', () {
      expect(() => Account.fromJson(json(isPro: 'yes')), throwsFormatException);
      for (final id in <Object?>[null, 7, '', 'usr/1', 'usr 1', 'x' * 65]) {
        expect(
          () => Account.fromJson(json()..['id'] = id),
          throwsFormatException,
          reason: '$id',
        );
      }
      expect(
        () => Account.fromJson(json()..remove('region')),
        throwsFormatException,
      );
      expect(
        () => Account.fromJson(json()..['email'] = 3),
        throwsFormatException,
      );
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

  group('DisplayName', () {
    test('trims, and keeps a name of 2 to 30 characters', () {
      expect(DisplayName.normalize('  Sample Trader '), 'Sample Trader');
      expect(DisplayName.normalize('Al'), 'Al');
      expect(DisplayName.normalize('x' * 30), 'x' * 30);
      // Characters, not UTF-16 units: an emoji counts once.
      expect(DisplayName.normalize('🦊' * 30), '🦊' * 30);
    });

    test('refuses too short, too long and hidden characters', () {
      for (final input in <String>[
        '',
        '   ',
        'A',
        'x' * 31,
        'Sample\nTrader',
        'Sample\u0000',
        'Sam\u0085ple',
        'Sample\u202ETrader',
        'Sample\u2066Trader',
        'Sample\u200FTrader',
      ]) {
        expect(DisplayName.normalize(input), isNull, reason: input);
      }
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

    test('minimum app version uses numeric major, minor and patch', () {
      final config = AppConfig.fromJson(json()..['minAppVersion'] = '1.10.2');
      for (final older in ['0.99.9', '1.9.9', '1.10.1', '1.10', '', null]) {
        expect(config.requiresUpdate(installed: older), isTrue);
      }
      for (final newer in ['1.10.2', '1.10.3', '1.11.0', '2.0.0']) {
        expect(config.requiresUpdate(installed: newer), isFalse);
      }
      expect(
        AppConfig.fromJson(json()..remove('minAppVersion')).requiresUpdate(),
        isFalse,
      );
      expect(
        AppConfig.fromJson(json()..['minAppVersion'] = 'invalid')
            .requiresUpdate(),
        isTrue,
      );
    });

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

    test('reads the Pro products and the subscription terms', () {
      final config = AppConfig.fromJson(
        json()
          ..['proProductIds'] = <Object?>['pro_monthly', 'pro_yearly']
          ..['disclosures'] = <String, Object?>{
            'version': 'v1',
            'howContractsWork': 'How',
            'riskDisclosure': 'Risk',
            'subscriptionTerms': 'Terms',
          },
      );

      expect(config.proProductIds, <String>['pro_monthly', 'pro_yearly']);
      expect(config.disclosures.subscriptionTerms, 'Terms');
      final none = AppConfig.fromJson(json());
      expect(none.proProductIds, isEmpty);
      expect(none.disclosures.subscriptionTerms, isNull);
      expect(
        () => AppConfig.fromJson(json()..['proProductIds'] = <Object?>[1]),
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

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/errors/app_exception.dart';
import 'package:foresight/core/network/api_endpoints.dart';
import 'package:foresight/core/security/redactor.dart';
import 'package:foresight/data/datasources/remote/account_remote_data_source.dart';
import 'package:foresight/data/datasources/remote/ai_brief_remote_data_source.dart';
import 'package:foresight/data/datasources/remote/alerts_remote_data_source.dart';
import 'package:foresight/data/datasources/remote/limits_remote_data_source.dart';
import 'package:foresight/data/datasources/remote/referrals_remote_data_source.dart';
import 'package:foresight/data/models/alert.dart';
import 'package:foresight/data/models/device.dart';
import 'package:foresight/data/models/price.dart';

import '../../../helpers/recording_api_client.dart';

const _ticker = 'SAMPLE-CPI-27JAN';

Map<String, Object?> _fixture(String path) =>
    jsonDecode(File('assets/mocks/$path').readAsStringSync())
        as Map<String, Object?>;

Map<String, Object?> _alert({
  String ticker = _ticker,
  String type = 'result',
  String? threshold,
}) => <String, Object?>{
  'id': 'alr_1',
  'ticker': ticker,
  'type': type,
  'threshold': threshold,
  'createdAt': '2026-12-12T10:00:00Z',
};

void main() {
  late RecordingApiClient api;

  setUp(() => api = RecordingApiClient());

  group('AlertsRemoteDataSource', () {
    late AlertsRemoteDataSource source;

    setUp(() => source = AlertsRemoteDataSource(api));

    test('reads the alerts', () async {
      api.respond = (_) => _fixture('alerts/list.json');

      final alerts = await source.alerts();

      expect(alerts, hasLength(2));
      expect(api.calls.single.method, 'GET');
      expect(api.calls.single.path, ApiEndpoints.alerts);
    });

    test(
      'creates a custom alert and checks the answer is that alert',
      () async {
        api.respond = (_) => _alert(type: 'price_above', threshold: '0.6000');

        final alert = await source.create(
          NewAlert(
            ticker: _ticker,
            type: AlertType.priceAbove,
            threshold: Price.parse('0.60', 'threshold'),
          ),
        );

        expect(alert.threshold, Price.parse('0.60', 'threshold'));
        final call = api.calls.single;
        expect(call.method, 'POST');
        expect(call.path, ApiEndpoints.alerts);
        expect(call.body, <String, Object?>{
          'ticker': _ticker,
          'type': 'price_above',
          'threshold': '0.6000',
        });
      },
    );

    test('an answer about another alert is malformed', () async {
      const request = NewAlert(ticker: _ticker, type: AlertType.result);
      for (final answer in <Map<String, Object?>>[
        _alert(ticker: 'SAMPLE-BTC-27JAN-100K'),
        _alert(type: 'closing_soon'),
        _alert(type: 'price_above', threshold: '0.6000'),
      ]) {
        api.respond = (_) => answer;
        await expectLater(source.create(request), throwsFormatException);
      }
    });

    test('never sends an invalid alert', () async {
      await expectLater(
        source.create(
          const NewAlert(ticker: _ticker, type: AlertType.priceAbove),
        ),
        throwsA(isA<ValidationException>()),
      );
      expect(api.calls, isEmpty);
    });

    test('deletes by id; a missing alert counts as deleted', () async {
      api.respond = (_) => null;
      await source.delete('alr_1');
      expect(api.calls.single.method, 'DELETE');
      expect(api.calls.single.path, ApiEndpoints.alert('alr_1'));

      api.respond = (_) => throw const NotFoundException();
      await source.delete('alr_2');

      api.respond = (_) => throw const NetworkException();
      await expectLater(
        source.delete('alr_3'),
        throwsA(isA<NetworkException>()),
      );
    });

    test('never puts a strange id into the path', () async {
      for (final id in <String>['', '../me', 'a/b', 'a b']) {
        await expectLater(
          source.delete(id),
          throwsA(isA<ValidationException>()),
          reason: id,
        );
      }
      expect(api.calls, isEmpty);
    });

    test('registers a push token with its platform', () async {
      api.respond = (_) => null;

      await source.registerDevice(
        token: 'mock-push-token:APA91b',
        platform: DevicePlatform.android,
      );

      final call = api.calls.single;
      expect(call.method, 'POST');
      expect(call.path, ApiEndpoints.devices);
      expect(call.body, <String, Object?>{
        'token': 'mock-push-token:APA91b',
        'platform': 'android',
      });
    });

    test('never sends an unusable token, and logs never show one', () async {
      for (final token in <String>['', 'has space', 'x' * 4097, 'tab\there']) {
        await expectLater(
          source.registerDevice(token: token, platform: DevicePlatform.ios),
          throwsA(isA<ValidationException>()),
        );
      }
      expect(api.calls, isEmpty);
      expect(Redactor.isSensitiveKey('token'), isTrue);
    });
  });

  group('AiBriefRemoteDataSource', () {
    late AiBriefRemoteDataSource source;

    setUp(() => source = AiBriefRemoteDataSource(api));

    test("reads the market's brief", () async {
      api.respond = (_) =>
          _fixture('ai_brief/brief.json')..['ticker'] = _ticker;

      final brief = await source.brief(_ticker);

      expect(brief.ticker, _ticker);
      expect(api.calls.single.path, ApiEndpoints.aiBrief(_ticker));
    });

    test("another market's brief is malformed", () async {
      api.respond = (_) => _fixture('ai_brief/brief.json');

      await expectLater(source.brief(_ticker), throwsFormatException);
    });

    test('a bad ticker sends nothing', () async {
      await expectLater(
        source.brief('not a ticker'),
        throwsA(isA<ValidationException>()),
      );
      expect(api.calls, isEmpty);
    });
  });

  group('ReferralsRemoteDataSource', () {
    late ReferralsRemoteDataSource source;

    setUp(() => source = ReferralsRemoteDataSource(api));

    test(
      'requires a confirmed sharing update and sends only the flag',
      () async {
        api.respond = (_) => _fixture('referrals/leaderboard.json');
        expect((await source.setSharing(sharing: true)).sharing, isTrue);
        expect(api.calls.single.method, 'PUT');
        expect(api.calls.single.path, '/leaderboard/friends/sharing');
        expect(api.calls.single.body, {'sharing': true});
        expect(api.calls.single.authenticated, isTrue);
        await expectLater(
          source.setSharing(sharing: false),
          throwsFormatException,
        );
      },
    );

    test(
      'replacement sends the expected code in an authenticated body',
      () async {
        api.respond = (_) => _fixture('referrals/summary.json');
        await expectLater(
          source.replaceCode('../me'),
          throwsA(isA<ValidationException>()),
        );
        expect(api.calls, isEmpty);
        expect((await source.replaceCode('PREVIOUS')).code, 'SAMPLE7');
        expect(api.calls.single.method, 'PUT');
        expect(api.calls.single.path, '/referrals/code');
        expect(api.calls.single.body, {'currentCode': 'PREVIOUS'});
        expect(api.calls.single.authenticated, isTrue);
        await expectLater(source.replaceCode('SAMPLE7'), throwsFormatException);
      },
    );

    test('reads the code and the leaderboard', () async {
      api.respond = (call) => switch (call.path) {
        ApiEndpoints.referrals => _fixture('referrals/summary.json'),
        _ => _fixture('referrals/leaderboard.json'),
      };

      expect((await source.summary()).code, 'SAMPLE7');
      expect((await source.leaderboard()).entries, hasLength(3));
      expect(api.calls.map((call) => call.path), <String>[
        ApiEndpoints.referrals,
        ApiEndpoints.friendsLeaderboard,
      ]);
    });

    test("redeems a friend's code; never a malformed one", () async {
      api.respond = (_) => null;

      await source.redeem('FRIEND7');
      await expectLater(
        source.redeem('friend7'),
        throwsA(isA<ValidationException>()),
      );

      final call = api.calls.single;
      expect(call.method, 'POST');
      expect(call.path, ApiEndpoints.redeemReferral);
      expect(call.body, <String, Object?>{'code': 'FRIEND7'});
    });
  });

  group('LimitsRemoteDataSource', () {
    late LimitsRemoteDataSource source;

    setUp(() => source = LimitsRemoteDataSource(api));

    test('reads the limits', () async {
      api.respond = (_) => _fixture('limits/limits.json');

      expect((await source.limits()).reminderOptions, <int>[15, 30, 60]);
      expect(api.calls.single.path, ApiEndpoints.limits);
    });

    test('sets the reminder, or turns it off', () async {
      for (final minutes in <int?>[30, null]) {
        api.respond = (_) =>
            _fixture('limits/limits.json')
              ..['sessionReminderMinutes'] = minutes;

        final limits = await source.setReminder(minutes);

        expect(limits.sessionReminderMinutes, minutes);
        expect(api.calls.last.method, 'PUT');
        expect(api.calls.last.body, <String, Object?>{
          'sessionReminderMinutes': minutes,
        });
      }
    });

    test('an answer that did not save the reminder is malformed', () async {
      api.respond = (_) => _fixture('limits/limits.json');

      await expectLater(source.setReminder(30), throwsFormatException);
    });

    test('never sends minutes out of range', () async {
      for (final minutes in <int>[0, -15, 1441]) {
        await expectLater(
          source.setReminder(minutes),
          throwsA(isA<ValidationException>()),
        );
      }
      expect(api.calls, isEmpty);
    });
  });

  group('AccountRemoteDataSource.updateDisplayName', () {
    late AccountRemoteDataSource source;

    setUp(() => source = AccountRemoteDataSource(api));

    test('sends the trimmed name and reads the account back', () async {
      api.respond = (_) =>
          _fixture('account/me.json')..['displayName'] = 'Sample Renamed';

      final account = await source.updateDisplayName('  Sample Renamed ');

      expect(account.displayName, 'Sample Renamed');
      final call = api.calls.single;
      expect(call.method, 'PATCH');
      expect(call.path, ApiEndpoints.me);
      expect(call.body, <String, Object?>{'displayName': 'Sample Renamed'});
    });

    test('never sends a name the rules refuse', () async {
      await expectLater(
        source.updateDisplayName('x'),
        throwsA(isA<ValidationException>()),
      );
      expect(api.calls, isEmpty);
    });
  });
}

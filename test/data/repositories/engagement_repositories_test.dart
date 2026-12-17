import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/errors/app_exception.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/network/api_endpoints.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/datasources/remote/ai_brief_remote_data_source.dart';
import 'package:foresight/data/datasources/remote/alerts_remote_data_source.dart';
import 'package:foresight/data/datasources/remote/limits_remote_data_source.dart';
import 'package:foresight/data/datasources/remote/referrals_remote_data_source.dart';
import 'package:foresight/data/models/alert.dart';
import 'package:foresight/data/models/device.dart';
import 'package:foresight/data/models/price.dart';
import 'package:foresight/data/repositories/impl/engagement_repositories.dart';

import '../../helpers/recording_api_client.dart';

const _ticker = 'SAMPLE-CPI-27JAN';

AppFailure _failure<T>(Result<T> result) => switch (result) {
  Err<T>(:final failure) => failure,
  Ok<T>() => throw StateError('expected a failure'),
};

T _ok<T>(Result<T> result) => switch (result) {
  Ok<T>(:final value) => value,
  Err<T>(:final failure) => throw StateError('failed: $failure'),
};

void main() {
  late RecordingApiClient api;

  setUp(() => api = RecordingApiClient());

  group('AlertsRepositoryImpl', () {
    late AlertsRepositoryImpl repository;

    setUp(
      () => repository = AlertsRepositoryImpl(
        remote: AlertsRemoteDataSource(api),
      ),
    );

    test('passes alerts through and maps refusals', () async {
      api.respond = (call) => switch (call.method) {
        'GET' => <String, Object?>{'items': <Object?>[]},
        _ => throw const RefusedException(Refusal.alertLimit),
      };

      expect(_ok(await repository.alerts()), isEmpty);
      final refused = _failure(
        await repository.create(
          const NewAlert(ticker: _ticker, type: AlertType.result),
        ),
      );
      expect(
        refused,
        isA<RefusedFailure>().having(
          (failure) => failure.refusal,
          'refusal',
          Refusal.alertLimit,
        ),
      );
    });

    test('a custom alert without Pro needs Pro', () async {
      api.respond = (_) => throw const ProRequiredException();

      final result = await repository.create(
        NewAlert(
          ticker: _ticker,
          type: AlertType.priceBelow,
          threshold: Price.parse('0.40', 'threshold'),
        ),
      );

      expect(_failure(result), isA<ProRequiredFailure>());
    });

    test('an invalid alert sends nothing', () async {
      final result = await repository.create(
        const NewAlert(ticker: _ticker, type: AlertType.priceBelow),
      );

      expect(_failure(result), isA<ValidationFailure>());
      expect(api.calls, isEmpty);
    });

    test('deletes, and registers a device', () async {
      api.respond = (_) => null;

      _ok(await repository.delete('alr_1'));
      _ok(
        await repository.registerDevice(
          token: 'mock-push-token',
          platform: DevicePlatform.android,
        ),
      );

      expect(api.calls.map((call) => call.path), <String>[
        ApiEndpoints.alert('alr_1'),
        ApiEndpoints.devices,
      ]);
    });
  });

  group('AiBriefRepositoryImpl', () {
    late AiBriefRepositoryImpl repository;

    setUp(
      () => repository = AiBriefRepositoryImpl(
        remote: AiBriefRemoteDataSource(api),
      ),
    );

    test('needs Pro, or finds no brief, or reads a bad one', () async {
      api.respond = (_) => throw const ProRequiredException();
      expect(
        _failure(await repository.brief(_ticker)),
        isA<ProRequiredFailure>(),
      );

      api.respond = (_) => throw const NotFoundException();
      expect(_failure(await repository.brief(_ticker)), isA<NotFoundFailure>());

      api.respond = (_) => <String, Object?>{'ticker': _ticker};
      expect(_failure(await repository.brief(_ticker)), isA<UnknownFailure>());
    });
  });

  group('ReferralsRepositoryImpl', () {
    late ReferralsRepositoryImpl repository;

    setUp(
      () => repository = ReferralsRepositoryImpl(
        remote: ReferralsRemoteDataSource(api),
      ),
    );

    test('reads the summary and the board; maps a refused code', () async {
      api.respond = (call) => switch (call.path) {
        ApiEndpoints.referrals => <String, Object?>{
          'code': 'SAMPLE7',
          'joinedCount': 0,
        },
        ApiEndpoints.friendsLeaderboard => <String, Object?>{
          'sharing': false,
          'entries': <Object?>[],
        },
        _ => throw const RefusedException(Refusal.ownCode),
      };

      expect(_ok(await repository.summary()).code, 'SAMPLE7');
      expect(_ok(await repository.leaderboard()).isAlone, isTrue);
      expect(
        _failure(await repository.redeem('SAMPLE7')),
        isA<RefusedFailure>().having(
          (failure) => failure.messageKey,
          'messageKey',
          'failure.own_code',
        ),
      );
    });
    test('replaces the code, and refuses one that did not change', () async {
      var code = 'NEWCODE7';
      api.respond = (_) => <String, Object?>{'code': code, 'joinedCount': 2};

      expect(_ok(await repository.replaceCode('SAMPLE7')).code, 'NEWCODE7');
      expect(api.calls.single.method, 'PUT');
      expect(api.calls.single.path, ApiEndpoints.replaceInvite);
      expect(api.calls.single.body, <String, Object?>{
        'currentCode': 'SAMPLE7',
      });

      code = 'SAMPLE7';
      expect(
        _failure(await repository.replaceCode('SAMPLE7')),
        isA<UnknownFailure>(),
      );
      expect(
        _failure(await repository.replaceCode('no')),
        isA<ValidationFailure>(),
      );
      expect(api.calls, hasLength(2));
    });

    test('saves sharing only when the server confirms it', () async {
      var confirmed = true;
      api.respond = (_) => <String, Object?>{
        'sharing': confirmed,
        'entries': <Object?>[],
      };

      expect(_ok(await repository.setSharing(sharing: true)).sharing, isTrue);
      expect(api.calls.single.method, 'PUT');
      expect(api.calls.single.path, ApiEndpoints.friendSharing);
      expect(api.calls.single.body, <String, Object?>{'sharing': true});

      confirmed = false;
      expect(
        _failure(await repository.setSharing(sharing: true)),
        isA<UnknownFailure>(),
      );
    });
  });

  group('LimitsRepositoryImpl', () {
    late LimitsRepositoryImpl repository;

    setUp(
      () => repository = LimitsRepositoryImpl(
        remote: LimitsRemoteDataSource(api),
      ),
    );

    test('reads and saves the reminder', () async {
      api.respond = (call) => <String, Object?>{
        'sessionReminderMinutes': call.method == 'PUT' ? 15 : null,
        'reminderOptions': <Object?>[15, 30],
      };

      expect(_ok(await repository.limits()).sessionReminderMinutes, isNull);
      expect(_ok(await repository.setReminder(15)).sessionReminderMinutes, 15);

      api.respond = (_) => throw const NetworkException();
      expect(_failure(await repository.setReminder(30)), isA<NetworkFailure>());
    });
  });
}

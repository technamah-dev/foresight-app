import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/config/feature_flags.dart';
import 'package:foresight/core/config/flavor.dart';
import 'package:foresight/core/errors/app_exception.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/errors/error_mapper.dart';
import 'package:foresight/core/network/api_endpoints.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:foresight/core/utils/logger.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/datasources/remote/account_remote_data_source.dart';
import 'package:foresight/data/datasources/remote/auth_remote_data_source.dart';
import 'package:foresight/data/datasources/remote/config_remote_data_source.dart';
import 'package:foresight/data/datasources/remote/eligibility_remote_data_source.dart';
import 'package:foresight/data/models/account.dart';
import 'package:foresight/data/models/otp_challenge.dart';
import 'package:foresight/data/repositories/impl/account_repository_impl.dart';
import 'package:foresight/data/repositories/impl/auth_repository_impl.dart';
import 'package:foresight/data/repositories/impl/config_repository_impl.dart';
import 'package:foresight/data/repositories/impl/eligibility_repository_impl.dart';

import '../../helpers/app_exceptions.dart';
import '../../helpers/fake_session_manager.dart';
import '../../helpers/recording_api_client.dart';
import '../../helpers/recording_logger.dart';

const _phone = OtpDestination.phone('+919876543210');

Map<String, Object?> _account({String? accepted}) => <String, Object?>{
  'id': 'usr_test',
  'region': 'IN',
  'isPro': false,
  'disclosures': <String, Object?>{
    'currentVersion': 'v1',
    'acceptedVersion': accepted,
  },
};

const Map<String, Object?> _eligibility = <String, Object?>{
  'practiceAllowed': true,
  'realMoneyAllowed': false,
};

Map<String, Object?> _config({bool realMoney = false}) => <String, Object?>{
  'featureFlags': <String, Object?>{'realMoneyTrading': realMoney},
  'disclosures': <String, Object?>{
    'version': 'v1',
    'howContractsWork': 'How',
    'riskDisclosure': 'Risk',
  },
};

T _ok<T>(Result<T> result) => switch (result) {
  Ok(:final value) => value,
  Err(:final failure) => fail('expected Ok, got $failure'),
};

AppFailure _err<T>(Result<T> result) => switch (result) {
  Ok() => fail('expected Err'),
  Err(:final failure) => failure,
};

void main() {
  late RecordingApiClient api;
  late FakeSessionManager session;
  late DateTime now;

  setUp(() {
    api = RecordingApiClient();
    session = FakeSessionManager();
    now = DateTime.utc(2026, 12, 12, 9);
  });

  tearDown(() => session.close());

  /// Every call of [act] fails with each AppException in turn, mapped to its
  /// failure.
  Future<void> expectFailuresMapped<T>(Future<Result<T>> Function() act) async {
    for (final exception in allAppExceptions) {
      api.respond = (_) => throw exception;
      expect(
        _err(await act()).runtimeType,
        ErrorMapper.toFailure(exception).runtimeType,
        reason: '$exception',
      );
    }
  }

  group('AuthRepository', () {
    late AuthRepositoryImpl repository;

    setUp(() {
      repository = AuthRepositoryImpl(
        remote: AuthRemoteDataSource(api: api, now: () => now),
        session: session,
      );
    });

    test('requests a code', () async {
      api.respond = (_) => <String, Object?>{'resendAfterSeconds': 30};

      final challenge = _ok(await repository.requestOtp(_phone));

      expect(challenge.resendAfter, const Duration(seconds: 30));
    });

    test('a verified code signs the session in', () async {
      api.respond = (_) => <String, Object?>{
        'accessToken': 'a',
        'refreshToken': 'r',
        'expiresIn': 900,
        'isNewUser': true,
      };

      expect(_ok(await repository.verifyOtp(_phone, '123456')), isTrue);
      expect(session.signIns.single.accessToken, 'a');
      expect(session.isAuthenticated, isTrue);
    });

    test('a wrong code is a validation failure and signs nothing in', () async {
      api.respond = (_) =>
          throw const ValidationException(fields: <String>{'code'});

      expect(
        _err(await repository.verifyOtp(_phone, '000000')),
        isA<ValidationFailure>(),
      );
      expect(session.signIns, isEmpty);
    });

    test('maps every failure', () async {
      await expectFailuresMapped(() => repository.requestOtp(_phone));
      await expectFailuresMapped(() => repository.verifyOtp(_phone, '1'));
      expect(session.signIns, isEmpty);
    });

    test('a malformed answer is an unknown failure, logged by type', () async {
      final logger = RecordingLogger();
      api.respond = (_) => <String, Object?>{'accessToken': 'a'};

      final failure = _err(
        await AuthRepositoryImpl(
          remote: AuthRemoteDataSource(api: api),
          session: session,
          logger: logger,
        ).verifyOtp(_phone, '123456'),
      );

      expect(failure, isA<UnknownFailure>());
      expect(logger.messagesAt(LogLevel.warning), <String>[
        'unexpected error: FormatException',
      ]);
      expect(logger.lines.join(), isNot(contains('123456')));
    });
  });

  group('AccountRepository', () {
    late AccountRepositoryImpl repository;

    setUp(() {
      repository = AccountRepositoryImpl(
        remote: AccountRemoteDataSource(api),
        session: session,
        now: () => now,
      );
    });

    tearDown(() => repository.dispose());

    int calls(String method) =>
        api.calls.where((call) => call.method == method).length;

    test('other sessions bypass account cache and keep this login', () async {
      api.respond = (c) => {'otherSessions': c.method == 'GET' ? 1 : 0};
      expect(_ok(await repository.otherSessions()), 1);
      expect(_ok(await repository.otherSessions()), 1);
      expect(calls('GET'), 2);
      expect(await repository.endOtherSessions(), isA<Ok<void>>());
      expect(session.signOuts, isEmpty);
    });

    test(
      'demo sign-outs reset on account changes without network calls',
      () async {
        final demo = AccountRepositoryImpl(
          remote: AccountRemoteDataSource(api),
          session: session,
          demoOtherSessions: 2,
        );
        addTearDown(demo.dispose);
        expect(_ok(await demo.otherSessions()), 2);
        await demo.endOtherSessions();
        expect(_ok(await demo.otherSessions()), 0);
        session.sessionGeneration++;
        expect(_ok(await demo.otherSessions()), 2);
        expect(api.calls, isEmpty);
      },
    );

    test('keeps the account for a minute', () async {
      api.respond = (_) => _account();

      await repository.me();
      now = now.add(const Duration(seconds: 59));
      await repository.me();
      expect(calls('GET'), 1);

      now = now.add(const Duration(seconds: 1));
      await repository.me();
      expect(calls('GET'), 2);
    });

    test('a refresh reads the account again, and keeps the new one', () async {
      api.respond = (_) => _account();

      await repository.me();
      await repository.me(refresh: true);
      await repository.me();

      expect(calls('GET'), 2);
    });

    test('every session change clears the account', () async {
      api.respond = (_) => _account();

      for (final event in SessionEvent.values) {
        await repository.me();
        session.emit(event);
        await pumpEventQueue();
      }
      await repository.me();

      expect(calls('GET'), SessionEvent.values.length + 1);
    });

    test('an answer that arrives after a sign-out is not kept', () async {
      final answer = Completer<Object?>();
      api.respond = (_) => answer.future;

      final loading = repository.me();
      await pumpEventQueue();
      session.emit(SessionEvent.signedOut);
      await pumpEventQueue();
      answer.complete(_account());
      await loading;
      api.respond = (_) => _account(accepted: 'v1');

      expect(
        _ok(await repository.me()).disclosures.acceptedCurrent,
        isTrue,
        reason: 'loaded again, not served from the cache',
      );
      expect(calls('GET'), 2);
    });

    test('accepting the disclosures updates the kept account', () async {
      api.respond = (call) => call.method == 'GET'
          ? _account()
          : <String, Object?>{
              'disclosures': <String, Object?>{
                'currentVersion': 'v1',
                'acceptedVersion': 'v1',
              },
            };

      expect(_ok(await repository.me()).disclosures.acceptedCurrent, isFalse);
      final accepted = _ok(await repository.acceptDisclosures('v1'));

      expect(accepted.acceptedCurrent, isTrue);
      expect(_ok(await repository.me()).disclosures.acceptedCurrent, isTrue);
      expect(calls('GET'), 1);
    });

    test('a new display name updates the kept account', () async {
      api.respond = (call) => call.method == 'GET'
          ? _account()
          : (_account()..['displayName'] = 'Sample Renamed');

      expect(_ok(await repository.me()).displayName, isNull);
      final renamed = _ok(await repository.updateDisplayName('Sample Renamed'));

      expect(renamed.displayName, 'Sample Renamed');
      expect(_ok(await repository.me()).displayName, 'Sample Renamed');
      expect(calls('GET'), 1);
    });

    test('a refused display name is its own failure', () async {
      api.respond = (_) =>
          throw const RefusedException(Refusal.invalidDisplayName);

      final result = await repository.updateDisplayName('Sample Renamed');

      expect(
        (result as Err<Account>).failure,
        isA<RefusedFailure>().having(
          (failure) => failure.refusal,
          'refusal',
          Refusal.invalidDisplayName,
        ),
      );
    });

    test('accepting with nothing kept stores nothing', () async {
      api.respond = (call) => call.method == 'POST'
          ? <String, Object?>{
              'disclosures': <String, Object?>{
                'currentVersion': 'v1',
                'acceptedVersion': 'v1',
              },
            }
          : _account();

      _ok(await repository.acceptDisclosures('v1'));
      await repository.me();

      expect(calls('GET'), 1);
    });

    test('saves the date of birth and the notification request', () async {
      _ok(await repository.setDateOfBirth(DateTime(2000, 1, 31)));
      _ok(await repository.requestRealMoneyNotification());

      expect(api.calls.map((call) => call.body), <Object?>[
        <String, Object?>{'dateOfBirth': '2000-01-31'},
        <String, Object?>{'notifyRealMoney': true},
      ]);
    });

    test('under age is a validation failure', () async {
      api.respond = (_) =>
          throw const ValidationException(fields: <String>{'dateOfBirth'});

      expect(
        _err(await repository.setDateOfBirth(DateTime(2015))),
        isA<ValidationFailure>(),
      );
    });

    test('deleting the account clears it and signs out', () async {
      api.respond = (_) => _account();
      session.isAuthenticated = true;
      await repository.me();

      _ok(await repository.deleteAccount('123456'));
      await repository.me();

      expect(api.calls.map((call) => call.method), <String>[
        'GET',
        'DELETE',
        'GET',
      ]);
      expect(api.calls[1].path, ApiEndpoints.me);
      expect(session.signOuts, <bool>[false]);
      expect(session.isAuthenticated, isFalse);
    });

    test('a failed deletion keeps the session', () async {
      api.respond = (_) => throw const ServerException(statusCode: 500);
      session.isAuthenticated = true;

      expect(
        _err(await repository.deleteAccount('123456')),
        isA<ServerFailure>(),
      );
      expect(session.signOuts, isEmpty);
      expect(session.isAuthenticated, isTrue);
    });

    test('maps every failure', () async {
      await expectFailuresMapped(repository.me);
      await expectFailuresMapped(
        () => repository.setDateOfBirth(DateTime(2000)),
      );
      await expectFailuresMapped(repository.requestRealMoneyNotification);
      await expectFailuresMapped(() => repository.acceptDisclosures('v1'));
      await expectFailuresMapped(() => repository.deleteAccount('123456'));
      expect(session.signOuts, isEmpty);
    });
  });

  group('EligibilityRepository', () {
    late EligibilityRepositoryImpl repository;

    setUp(() {
      repository = EligibilityRepositoryImpl(
        remote: EligibilityRemoteDataSource(api),
        sessionEvents: session.events,
        now: () => now,
      );
      api.respond = (_) => _eligibility;
    });

    tearDown(() => repository.dispose());

    test('keeps the answer for a minute', () async {
      expect(_ok(await repository.check()).practiceAllowed, isTrue);
      await repository.check();
      now = now.add(EligibilityRepositoryImpl.cacheTtl);
      await repository.check();

      expect(api.calls, hasLength(2));
    });

    test('a session change clears it', () async {
      await repository.check();
      session.emit(SessionEvent.signedOut);
      await pumpEventQueue();
      await repository.check();

      expect(api.calls, hasLength(2));
    });

    test('failures are not kept, and are mapped', () async {
      await expectFailuresMapped(repository.check);
      api.respond = (_) => _eligibility;

      _ok(await repository.check());
    });
  });

  group('ConfigRepository', () {
    late FeatureFlagService flags;
    late ConfigRepositoryImpl repository;

    setUp(() {
      flags = FeatureFlagService(
        flavor: Flavor.dev,
        realMoneyAllowedByBuild: true,
      );
      repository = ConfigRepositoryImpl(
        remote: ConfigRemoteDataSource(api),
        featureFlags: flags,
        sessionEvents: session.events,
        now: () => now,
      );
    });

    tearDown(() => repository.dispose());

    test(
      'session changes clear flags but never remove an update block',
      () async {
        api.respond = (_) =>
            _config(realMoney: true)..['minAppVersion'] = '999.1.0';
        await repository.load();
        expect(flags.updateRequired.value, isTrue);
        session.emit(SessionEvent.expired);
        await pumpEventQueue();
        expect(flags.remote.realMoneyTrading, isFalse);
        api.respond = (_) => _config();
        await repository.load();
        expect(flags.updateRequired.value, isTrue);
      },
    );

    test('keeps the config for ten minutes', () async {
      api.respond = (_) => _config();

      await repository.load();
      now = now.add(const Duration(minutes: 9, seconds: 59));
      await repository.load();
      expect(api.calls, hasLength(1));

      now = now.add(const Duration(seconds: 1));
      await repository.load();
      expect(api.calls, hasLength(2));
    });

    test('refresh loads again inside the ten minutes', () async {
      api.respond = (_) => _config();

      await repository.load();
      _ok(await repository.load(refresh: true));
      await repository.load();

      expect(api.calls, hasLength(2));
    });

    test('applies the flags it loads', () async {
      api.respond = (_) => _config(realMoney: true);

      _ok(await repository.load());

      expect(flags.remote.realMoneyTrading, isTrue);
      expect(flags.isEnabled(Feature.realMoneyTrading), isTrue);
    });

    test('the build guard still decides', () async {
      api.respond = (_) => _config(realMoney: true);
      final locked = FeatureFlagService(
        flavor: Flavor.prod,
        realMoneyAllowedByBuild: false,
      );

      await ConfigRepositoryImpl(
        remote: ConfigRemoteDataSource(api),
        featureFlags: locked,
        sessionEvents: const Stream<SessionEvent>.empty(),
      ).load();

      expect(locked.remote.realMoneyTrading, isTrue);
      expect(locked.isEnabled(Feature.realMoneyTrading), isFalse);
    });

    test('a session change clears it', () async {
      api.respond = (_) => _config();

      await repository.load();
      session.emit(SessionEvent.expired);
      await pumpEventQueue();
      await repository.load();

      expect(api.calls, hasLength(2));
    });

    test('a failure keeps the old flags, and is mapped', () async {
      await expectFailuresMapped(repository.load);

      expect(flags.remote.realMoneyTrading, isFalse);
    });
  });
}

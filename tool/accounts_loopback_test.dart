// Run with flutter test tool/accounts_loopback_test.dart and the sibling
// backend checkout. Production network settings are unchanged.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/errors/app_exception.dart';
import 'package:foresight/core/network/api_client.dart';
import 'package:foresight/core/network/auth_token_api.dart';
import 'package:foresight/core/network/interceptors/auth_interceptor.dart';
import 'package:foresight/core/services/secure_session_service.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/datasources/remote/account_remote_data_source.dart';
import 'package:foresight/data/datasources/remote/auth_remote_data_source.dart';
import 'package:foresight/data/datasources/remote/config_remote_data_source.dart';
import 'package:foresight/data/datasources/remote/eligibility_remote_data_source.dart';
import 'package:foresight/data/models/otp_challenge.dart';
import 'package:foresight/data/repositories/impl/account_repository_impl.dart';
import 'package:foresight/data/repositories/impl/eligibility_repository_impl.dart';
import 'package:foresight/domain/onboarding_flow.dart';

import '../test/helpers/fake_secure_storage_service.dart';

void main() {
  for (final contact in const [
    OtpDestination.email('local@example.test'),
    OtpDestination.phone('+12025550100'),
  ]) {
    test('Fastify and Flutter onboarding by ${contact.channel.name}', () async {
      const backend = '../foresight-backend';
      expect(
        jsonDecode(await File('$backend/test/accounts.json').readAsString()),
        jsonDecode(await File('test/contracts/accounts.json').readAsString()),
      );
      final dir = await Directory.systemTemp.createTemp('foresight-');
      addTearDown(() => dir.delete(recursive: true));
      final server = await Process.start(
        'node',
        ['--import', 'tsx', 'test/loopback.ts', dir.path],
        workingDirectory: Directory(backend).absolute.path,
        environment: {'NODE_ENV': 'test'},
      ).timeout(const Duration(seconds: 5));
      final lines = StreamIterator(
        server.stdout.transform(utf8.decoder).transform(const LineSplitter()),
      );
      final errors = server.stderr.transform(utf8.decoder).join();
      addTearDown(() async {
        await server.stdin.close();
        await lines.cancel();
        final exit = await server.exitCode.timeout(
          const Duration(seconds: 5),
          onTimeout: () {
            server.kill();
            return -1;
          },
        );
        expect(exit, 0, reason: await errors);
      });
      expect(
        await lines.moveNext().timeout(const Duration(seconds: 5)),
        isTrue,
      );
      final base = '${lines.current}/v1';
      expect(Uri.parse(base).host, '127.0.0.1');
      Future<void> command(String name) async {
        server.stdin.writeln(name);
        expect(
          await lines.moveNext().timeout(const Duration(seconds: 5)),
          isTrue,
        );
        expect(lines.current, 'ok');
      }

      Future<String> inbox() => File('${dir.path}/inbox').readAsString();
      Dio client() {
        final dio = Dio(BaseOptions(baseUrl: base));
        addTearDown(dio.close);
        return dio;
      }

      final public = client();
      final tokenApi = DioAuthTokenApi(public);
      final api = DioApiClient(public);
      final auth = AuthRemoteDataSource(api: api);
      final store = FakeSecureStorageService();
      SecureSessionService device() =>
          SecureSessionService(storage: store, tokenApi: tokenApi);
      final cold = device();
      await cold.restore();
      expect(cold.isAuthenticated, isFalse);
      expect(
        (await ConfigRemoteDataSource(
          api,
        ).load()).featureFlags.realMoneyTrading,
        isFalse,
      );
      await auth.requestOtp(contact);
      final code = await inbox();
      await expectLater(
        auth.verifyOtp(contact, code == '111111' ? '222222' : '111111'),
        throwsA(isA<ValidationException>()),
      );
      final first = await auth.verifyOtp(contact, code);
      expect(first.isNewUser, isTrue);
      await cold.signIn(first.tokens);
      final restored = device();
      await restored.restore();
      expect(await restored.refreshTokens(), isTrue);
      final dio = client();
      dio.interceptors.add(AuthInterceptor(tokens: restored, dio: dio));
      final signed = DioApiClient(dio);
      final account = AccountRemoteDataSource(signed);
      Future<OnboardingStep> next() async {
        final accounts = AccountRepositoryImpl(
          remote: account,
          session: restored,
        );
        final eligibility = EligibilityRepositoryImpl(
          remote: EligibilityRemoteDataSource(signed),
          sessionEvents: restored.events,
        );
        try {
          final result = await OnboardingFlow(
            eligibility: eligibility,
            account: accounts,
            session: restored,
          ).next();
          return (result as Ok<OnboardingStep>).value;
        } finally {
          await accounts.dispose();
          await eligibility.dispose();
        }
      }

      expect(await next(), OnboardingStep.regionCheck);
      await account.setDateOfBirth(DateTime(1998));
      await account.acceptDisclosures('v1');
      await account.updateDisplayName('Example');
      expect((await account.me()).displayName, 'Example');
      expect(await next(), OnboardingStep.done);
      await command('blocked');
      expect(await next(), OnboardingStep.regionCheck);
      await command('allowed');
      await command('revise');
      expect(await next(), OnboardingStep.regionCheck);
      await account.acceptDisclosures('v2');
      expect(await next(), OnboardingStep.done);
      await command('advance');
      await auth.requestOtp(contact);
      final other = await auth.verifyOtp(contact, await inbox());
      expect(other.isNewUser, isFalse);
      await account.requestDeletionCode();
      final repo = AccountRepositoryImpl(remote: account, session: restored);
      addTearDown(repo.dispose);
      expect(await repo.deleteAccount(await inbox()), isA<Ok<void>>());
      expect(restored.isAuthenticated, isFalse);
      expect(store.values, isEmpty);
      await expectLater(
        tokenApi.refresh(other.tokens.refreshToken),
        throwsA(isA<UnauthorizedException>()),
      );
    });
  }
}

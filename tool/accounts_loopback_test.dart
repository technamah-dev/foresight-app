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
import 'package:foresight/core/utils/idempotency.dart';
import 'package:foresight/core/utils/result.dart';
import 'package:foresight/data/datasources/remote/account_remote_data_source.dart';
import 'package:foresight/data/datasources/remote/ai_brief_remote_data_source.dart';
import 'package:foresight/data/datasources/remote/alerts_remote_data_source.dart';
import 'package:foresight/data/datasources/remote/auth_remote_data_source.dart';
import 'package:foresight/data/datasources/remote/config_remote_data_source.dart';
import 'package:foresight/data/datasources/remote/eligibility_remote_data_source.dart';
import 'package:foresight/data/datasources/remote/notices_remote_data_source.dart';
import 'package:foresight/data/datasources/remote/practice_remote_data_source.dart';
import 'package:foresight/data/datasources/remote/referrals_remote_data_source.dart';
import 'package:foresight/data/datasources/remote/watchlist_remote_data_source.dart';
import 'package:foresight/data/models/alert.dart';
import 'package:foresight/data/models/device.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/otp_challenge.dart';
import 'package:foresight/data/models/points.dart';
import 'package:foresight/data/models/practice.dart';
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
      final practice = PracticeRemoteDataSource(signed);
      await expectLater(practice.portfolio(), throwsA(isA<ServerException>()));
      await account.setDateOfBirth(DateTime(1998));
      await account.acceptDisclosures('v1');
      await account.updateDisplayName('Example');
      expect((await account.me()).displayName, 'Example');
      expect(await next(), OnboardingStep.done);
      await command('blocked');
      expect(await next(), OnboardingStep.regionCheck);
      await expectLater(
        practice.portfolio(),
        throwsA(isA<ForbiddenRegionException>()),
      );
      await command('allowed');
      await command('revise');
      expect(await next(), OnboardingStep.regionCheck);
      await expectLater(practice.portfolio(), throwsA(isA<ServerException>()));
      await account.acceptDisclosures('v2');
      expect(await next(), OnboardingStep.done);
      const ticker = 'SAMPLE-CPI-27JAN';
      final watches = WatchlistRemoteDataSource(signed);
      await watches.add(ticker);
      await watches.add(ticker);
      expect(await watches.list(), [ticker]);
      final alerts = AlertsRemoteDataSource(signed);
      await alerts.registerDevice(
        token: 'local-test-token',
        platform: DevicePlatform.android,
      );
      const rule = NewAlert(ticker: ticker, type: AlertType.result);
      final alert = await alerts.create(rule);
      expect((await alerts.alerts()).single.id, alert.id);
      await expectLater(alerts.create(rule), throwsA(isA<RefusedException>()));
      await watches.remove(ticker);
      expect(await watches.list(), isEmpty);
      await exercisePractice(practice, command);
      await command('check-alert');
      final notices = NoticesRemoteDataSource(signed);
      final notice = (await notices.list()).items.single;
      expect(notice.read, isFalse);
      expect(notice.event.ticker, ticker);
      await command('retry-alert');
      final retried = (await notices.list()).items.single;
      expect(retried.event.id, notice.event.id);
      expect(retried.read, isFalse);
      expect((await notices.list()).pushPaused, isFalse);
      await notices.setPushPaused(paused: true);
      expect((await notices.list()).pushPaused, isTrue);
      await notices.markBatch([notice.event.id]);
      expect((await notices.list()).items.single.read, isTrue);
      await notices.setPushPaused(paused: false);
      expect((await notices.list()).pushPaused, isFalse);
      await notices.markRead(notice.event.id);
      expect((await notices.list()).items.single.read, isTrue);
      final briefs = AiBriefRemoteDataSource(signed);
      await expectLater(
        briefs.brief(ticker),
        throwsA(isA<ProRequiredException>()),
      );
      await command('purchase');
      expect((await account.me()).isPro, isTrue);
      expect((await briefs.brief(ticker)).sources.single.host, 'example.com');
      await command('revoke');
      expect((await account.me()).isPro, isFalse);
      await expectLater(
        briefs.brief(ticker),
        throwsA(isA<ProRequiredException>()),
      );
      await alerts.delete(alert.id);
      expect(await alerts.alerts(), isEmpty);
      final referrals = ReferralsRemoteDataSource(signed);
      final summary = await referrals.summary();
      expect(summary.rewardNote, isNull);
      await expectLater(
        referrals.redeem(summary.code),
        throwsA(isA<RefusedException>()),
      );
      final row = (await referrals.leaderboard()).entries.single;
      expect(row.isYou, isTrue);
      expect(row.rank, 1);
      expect(row.brier?.tenThousandths, 1849);
      const guest = OtpDestination.email('guest@example.test');
      await auth.requestOtp(guest);
      final guestLogin = await auth.verifyOtp(guest, await inbox());
      final guestDio = client();
      guestDio.options.headers[ApiHeaders.authorization] =
          'Bearer ${guestLogin.tokens.accessToken}';
      final guestApi = DioApiClient(guestDio);
      final friend = AccountRemoteDataSource(guestApi);
      await friend.setDateOfBirth(DateTime(1995));
      await friend.acceptDisclosures('v2');
      final guestReferrals = ReferralsRemoteDataSource(guestApi);
      final replacement = await referrals.replaceCode(summary.code);
      expect(replacement.code, isNot(summary.code));
      expect(
        (await referrals.replaceCode(summary.code)).code,
        replacement.code,
      );
      await expectLater(
        guestReferrals.redeem(summary.code),
        throwsA(isA<RefusedException>()),
      );
      await guestReferrals.redeem(replacement.code);
      expect((await referrals.summary()).joinedCount, 1);
      expect((await guestReferrals.leaderboard()).sharing, isFalse);
      expect((await referrals.setSharing(sharing: true)).isAlone, isTrue);
      expect((await guestReferrals.leaderboard()).isAlone, isTrue);
      final friends = (await guestReferrals.setSharing(sharing: true)).entries;
      expect(friends.first.displayName, 'Example');
      expect(friends.last.isYou, isTrue);
      expect(friends.last.rank, isNull);
      expect((await referrals.setSharing(sharing: false)).isAlone, isTrue);
      expect((await guestReferrals.leaderboard()).isAlone, isTrue);
      expect((await referrals.setSharing(sharing: true)).entries, hasLength(2));
      await command('advance');
      await auth.requestOtp(contact);
      final other = await auth.verifyOtp(contact, await inbox());
      expect(other.isNewUser, isFalse);
      expect(await account.otherSessions(), 1);
      await account.endOtherSessions();
      expect(await account.otherSessions(), 0);
      await expectLater(
        tokenApi.refresh(other.tokens.refreshToken),
        throwsA(isA<UnauthorizedException>()),
      );
      expect((await account.me()).displayName, 'Example');
      await command('advance');
      await auth.requestOtp(contact);
      final remaining = await auth.verifyOtp(contact, await inbox());
      expect(await account.otherSessions(), 1);
      await account.requestDeletionCode();
      final repo = AccountRepositoryImpl(remote: account, session: restored);
      addTearDown(repo.dispose);
      expect(await repo.deleteAccount(await inbox()), isA<Ok<void>>());
      expect(restored.isAuthenticated, isFalse);
      expect(store.values, isEmpty);
      expect((await guestReferrals.leaderboard()).isAlone, isTrue);
      await expectLater(
        tokenApi.refresh(remaining.tokens.refreshToken),
        throwsA(isA<UnauthorizedException>()),
      );
    });
  }
}

Future<void> exercisePractice(
  PracticeRemoteDataSource practice,
  Future<void> Function(String) command,
) async {
  const keys = IdempotencyKeys();
  const ticker = 'SAMPLE-CPI-27JAN';
  expect((await practice.portfolio()).balance.toJson(), '10000.00');
  final buy = OrderRequest(
    ticker: ticker,
    side: MarketSide.yes,
    amount: Points.whole(42),
  );
  final id = keys.next();
  final fill = await practice.placeOrder(buy, idempotencyKey: id);
  expect(fill.contracts, 100);
  expect(fill.cost.toJson(), '42.00');
  await command('mark');
  expect(
    (await practice.placeOrder(buy, idempotencyKey: id)).orderId,
    fill.orderId,
  );
  expect((await practice.position(ticker)).unrealizedPnl?.toJson(), '1.00');
  expect((await practice.portfolio()).openPositionsValue.toJson(), '43.00');
  final closeId = keys.next();
  final sold = await practice.closePosition(ticker, idempotencyKey: closeId);
  expect(sold.realizedPnl.toJson(), '1.00');
  expect(
    (await practice.closePosition(
      ticker,
      idempotencyKey: closeId,
    )).proceeds.toJson(),
    '43.00',
  );
  final no = OrderRequest(
    ticker: ticker,
    side: MarketSide.no,
    amount: Points.whole(57),
  );
  await practice.placeOrder(no, idempotencyKey: keys.next());
  await command('resolve');
  await command('resolve');
  final finalBook = await practice.portfolio();
  expect(finalBook.balance.toJson(), '10044.00');
  expect(finalBook.settledPositions.single.payout?.toJson(), '100.00');
  expect(finalBook.forecastScore.resolvedCount, 1);
  expect(finalBook.forecastScore.brier?.tenThousandths, 1849);
  expect((await practice.activity()).items.map((e) => e.type), [
    ActivityType.payout,
    ActivityType.buy,
    ActivityType.sell,
    ActivityType.buy,
    ActivityType.grant,
  ]);
  await expectLater(
    practice.placeOrder(no, idempotencyKey: keys.next()),
    throwsA(
      isA<TradeRejectedException>().having(
        (e) => e.reason,
        'reason',
        TradeRejection.marketClosed,
      ),
    ),
  );
}

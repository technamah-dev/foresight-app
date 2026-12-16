// The remote data sources against the dev mock API: every fixture the
// onboarding and the market screens read must parse.
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/errors/app_exception.dart';
import 'package:foresight/core/network/api_client.dart';
import 'package:foresight/data/datasources/remote/account_remote_data_source.dart';
import 'package:foresight/data/datasources/remote/auth_remote_data_source.dart';
import 'package:foresight/data/datasources/remote/config_remote_data_source.dart';
import 'package:foresight/data/datasources/remote/eligibility_remote_data_source.dart';
import 'package:foresight/data/datasources/remote/markets_remote_data_source.dart';
import 'package:foresight/data/models/candle.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/market_query.dart';
import 'package:foresight/data/models/otp_challenge.dart';

import '../../../helpers/mock_api_client.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const phone = OtpDestination.phone('+919876543210');
  late ApiClient api;

  setUp(() => api = mockApiClient());

  test('sign-in by code', () async {
    final source = AuthRemoteDataSource(api: api);

    final challenge = await source.requestOtp(phone);
    final verified = await source.verifyOtp(phone, '123456');

    expect(challenge.resendAfter, const Duration(seconds: 30));
    expect(verified.tokens.accessToken, 'mock-access-token-1');
    expect(verified.isNewUser, isTrue);
  });

  test('the account: not accepted, then accepted', () async {
    final source = AccountRemoteDataSource(api);

    final account = await source.me();
    await source.setDateOfBirth(DateTime(2000));
    await source.requestRealMoneyNotification();
    final accepted = await source.acceptDisclosures(
      account.disclosures.currentVersion,
    );
    await source.deleteAccount('123456');

    expect(account.isPro, isFalse);
    expect(account.disclosures.acceptedCurrent, isFalse);
    expect(accepted.acceptedCurrent, isTrue);
    expect(accepted.currentVersion, account.disclosures.currentVersion);
  });

  test('eligibility: practice only, 18+', () async {
    final eligibility = await EligibilityRemoteDataSource(api).check();

    expect(eligibility.practiceAllowed, isTrue);
    expect(eligibility.realMoneyAllowed, isFalse);
    expect(eligibility.minimumAge, 18);
  });

  test('config: real money off, placeholder legal texts', () async {
    final config = await ConfigRemoteDataSource(api).load();

    expect(config.featureFlags.realMoneyTrading, isFalse);
    expect(config.disclosures.howContractsWork, startsWith('[TODO'));
    expect(config.disclosures.riskDisclosure, startsWith('[TODO'));
  });

  test('markets: two pages, filters, a detail and candles', () async {
    final source = MarketsRemoteDataSource(api);

    final first = await source.list(MarketQuery());
    final second = await source.list(MarketQuery(), cursor: first.nextCursor);
    final crypto = await source.list(
      MarketQuery(category: MarketCategory.crypto),
    );
    final search = await source.list(MarketQuery(search: 'BITCOIN'));
    final detail = await source.detail('SAMPLE-CPI-27JAN');
    final candles = await source.candles(
      'SAMPLE-BTC-27JAN-100K',
      CandleRange.month,
    );

    expect(first.markets, hasLength(3));
    expect(first.hasMore, isTrue);
    expect(second.markets.single.ticker, 'SAMPLE-NYC-SNOW-27JAN');
    expect(second.hasMore, isFalse);
    expect(crypto.markets.single.ticker, 'SAMPLE-BTC-27JAN-100K');
    expect(search.markets.single.ticker, 'SAMPLE-BTC-27JAN-100K');
    expect(detail.rulesPrimary, isNotNull);
    expect(candles.ticker, 'SAMPLE-BTC-27JAN-100K');
    expect(candles.range, CandleRange.month);
    expect(candles.points, hasLength(24));
    await expectLater(
      source.detail('SAMPLE-NONE'),
      throwsA(isA<NotFoundException>()),
    );
  });
}

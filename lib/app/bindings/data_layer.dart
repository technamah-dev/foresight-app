import 'package:foresight/core/config/feature_flags.dart';
import 'package:foresight/core/network/api_client.dart';
import 'package:foresight/core/services/session_service.dart';
import 'package:foresight/core/utils/logger.dart';
import 'package:foresight/data/datasources/mock/mock_library.dart';
import 'package:foresight/data/datasources/mock/mock_referrals.dart';
import 'package:foresight/data/datasources/remote/account_remote_data_source.dart';
import 'package:foresight/data/datasources/remote/ai_brief_remote_data_source.dart';
import 'package:foresight/data/datasources/remote/alerts_remote_data_source.dart';
import 'package:foresight/data/datasources/remote/auth_remote_data_source.dart';
import 'package:foresight/data/datasources/remote/config_remote_data_source.dart';
import 'package:foresight/data/datasources/remote/eligibility_remote_data_source.dart';
import 'package:foresight/data/datasources/remote/limits_remote_data_source.dart';
import 'package:foresight/data/datasources/remote/markets_remote_data_source.dart';
import 'package:foresight/data/datasources/remote/notices_remote_data_source.dart';
import 'package:foresight/data/datasources/remote/practice_remote_data_source.dart';
import 'package:foresight/data/datasources/remote/referrals_remote_data_source.dart';
import 'package:foresight/data/datasources/remote/watchlist_remote_data_source.dart';
import 'package:foresight/data/repositories/account_repository.dart';
import 'package:foresight/data/repositories/ai_brief_repository.dart';
import 'package:foresight/data/repositories/alerts_repository.dart';
import 'package:foresight/data/repositories/auth_repository.dart';
import 'package:foresight/data/repositories/config_repository.dart';
import 'package:foresight/data/repositories/eligibility_repository.dart';
import 'package:foresight/data/repositories/impl/account_repository_impl.dart';
import 'package:foresight/data/repositories/impl/auth_repository_impl.dart';
import 'package:foresight/data/repositories/impl/config_repository_impl.dart';
import 'package:foresight/data/repositories/impl/eligibility_repository_impl.dart';
import 'package:foresight/data/repositories/impl/engagement_repositories.dart';
import 'package:foresight/data/repositories/impl/library_repository_impl.dart';
import 'package:foresight/data/repositories/impl/market_repository_impl.dart';
import 'package:foresight/data/repositories/impl/practice_trading_repository.dart';
import 'package:foresight/data/repositories/library_repository.dart';
import 'package:foresight/data/repositories/limits_repository.dart';
import 'package:foresight/data/repositories/market_repository.dart';
import 'package:foresight/data/repositories/referrals_repository.dart';
import 'package:foresight/data/repositories/trading_repository.dart';
import 'package:foresight/domain/onboarding_flow.dart';
import 'package:get/get.dart';

/// The repositories, under their interface types, and the use cases. Shared
/// by `InitialBinding` and the test binding, so tests run the real data
/// layer over whatever `ApiClient` they give.
abstract final class DataLayer {
  static void register({
    required ApiClient api,
    required SessionManager session,
    required FeatureFlagService featureFlags,
    required AppLogger logger,
    bool permanent = false,
    bool demoEngagement = false,
  }) {
    final account = AccountRepositoryImpl(
      remote: AccountRemoteDataSource(api),
      demoOtherSessions: demoEngagement ? 2 : null,
      session: session,
      logger: logger,
    );
    final eligibility = EligibilityRepositoryImpl(
      remote: EligibilityRemoteDataSource(api),
      sessionEvents: session.events,
      logger: logger,
    );
    final referrals = ReferralsRepositoryImpl(
      remote: ReferralsRemoteDataSource(api),
      logger: logger,
    );
    Get
      ..put<AuthRepository>(
        AuthRepositoryImpl(
          remote: AuthRemoteDataSource(api: api),
          session: session,
          logger: logger,
        ),
        permanent: permanent,
      )
      ..put<AccountRepository>(account, permanent: permanent)
      ..put<EligibilityRepository>(eligibility, permanent: permanent)
      ..put<ConfigRepository>(
        ConfigRepositoryImpl(
          remote: ConfigRemoteDataSource(api),
          featureFlags: featureFlags,
          sessionEvents: session.events,
          logger: logger,
        ),
        permanent: permanent,
      )
      ..put<MarketRepository>(
        MarketRepositoryImpl(
          remote: MarketsRemoteDataSource(api),
          sessionEvents: session.events,
          logger: logger,
        ),
        permanent: permanent,
      )
      // Phase 1 only: the Phase 2 KalshiTsvTradingRepository is never
      // registered here.
      ..put<TradingRepository>(
        PracticeTradingRepository(
          remote: PracticeRemoteDataSource(api),
          logger: logger,
        ),
        permanent: permanent,
      )
      ..put<LibraryRepository>(
        demoEngagement
            ? MockLibrary(session)
            : LibraryRepositoryImpl(
                WatchlistRemoteDataSource(api),
                NoticesRemoteDataSource(api),
              ),
        permanent: permanent,
      )
      ..put<AlertsRepository>(
        AlertsRepositoryImpl(
          remote: AlertsRemoteDataSource(api),
          logger: logger,
        ),
        permanent: permanent,
      )
      ..put<AiBriefRepository>(
        AiBriefRepositoryImpl(
          remote: AiBriefRemoteDataSource(api),
          logger: logger,
        ),
        permanent: permanent,
      )
      ..put<ReferralsRepository>(
        demoEngagement ? MockReferrals(session, referrals) : referrals,
        permanent: permanent,
      )
      ..put<LimitsRepository>(
        LimitsRepositoryImpl(
          remote: LimitsRemoteDataSource(api),
          logger: logger,
        ),
        permanent: permanent,
      )
      ..put<OnboardingFlow>(
        OnboardingFlow(
          eligibility: eligibility,
          account: account,
          session: session,
        ),
        permanent: permanent,
      );
  }
}

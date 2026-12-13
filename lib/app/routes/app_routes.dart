abstract final class Routes {
  /// The initial route: loads the server state of a restored session.
  static const launch = '/launch';
  static const welcome = '/welcome';
  static const signUp = '/sign-up';
  static const otp = '/otp';
  static const regionCheck = '/onboarding/region';
  static const ageRisk = '/onboarding/age-risk';
  static const home = '/home';
  static const markets = '/markets';
  static const marketDetail = '/markets/:ticker';

  /// [marketDetail] for one market.
  static String marketDetailOf(String ticker) => _of(marketDetail, ticker);

  /// [tradeSheet] for one market.
  static String tradeSheetOf(String ticker) => _of(tradeSheet, ticker);

  /// [position] in one market.
  static String positionOf(String ticker) => _of(position, ticker);

  /// [payout] of one market's settled position.
  static String payoutOf(String ticker) => _of(payout, ticker);

  /// [aiBrief] for one market.
  static String aiBriefOf(String ticker) => _of(aiBrief, ticker);

  /// [marketAlerts] for one market.
  static String marketAlertsOf(String ticker) => _of(marketAlerts, ticker);

  /// [realMoneyOrder] for one market.
  static String realMoneyOrderOf(String ticker) => _of(realMoneyOrder, ticker);

  static String _of(String route, String ticker) =>
      route.replaceFirst(':ticker', Uri.encodeComponent(ticker));

  static const tradeSheet = '/markets/:ticker/trade';
  static const aiBrief = '/markets/:ticker/brief';
  static const marketAlerts = '/markets/:ticker/alerts';
  static const orderResult = '/order-result';
  static const portfolio = '/portfolio';
  static const position = '/positions/:ticker';
  static const payout = '/payouts/:ticker';
  static const activity = '/activity';
  static const alerts = '/alerts';
  static const pro = '/pro';
  static const referral = '/invite';
  static const profile = '/profile';
  static const limits = '/limits';
  static const accountDeletion = '/account/delete';

  // Phase 2 (Sprint 6): shells behind the realMoneyTrading flag and the
  // server's eligibility.
  static const realMoney = '/real-money';
  static const realMoneyVerify = '/real-money/verify';
  static const realMoneyDeposit = '/real-money/deposit';
  static const realMoneyWithdraw = '/real-money/withdraw';
  static const realMoneyOrder = '/markets/:ticker/real-money';
  static const notFound = '/not-found';
}

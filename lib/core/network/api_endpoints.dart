/// Paths of our backend (build spec section 7), relative to the `/v1` base
/// URL in `Env.apiBaseUrl`. No hosts here: hosts live only in `Env`.
abstract final class ApiEndpoints {
  // Auth
  static const otpRequest = '/auth/otp/request';
  static const otpVerify = '/auth/otp/verify';
  static const social = '/auth/social';
  static const refresh = '/auth/refresh';
  static const logout = '/auth/logout';
  static const logoutAll = '/auth/logout-all';

  // Account (GET, PATCH and DELETE /me)
  static const me = '/me';
  static const otherSessions = '/me/sessions/others';
  static const deletionCode = '/me/deletion-code';
  static const consents = '/me/consents';

  // Eligibility and config
  static const eligibilityCheck = '/eligibility/check';
  static const config = '/config';

  // Markets
  static const markets = '/markets';

  static String market(String ticker) =>
      '/markets/${Uri.encodeComponent(ticker)}';

  static String orderbook(String ticker) => '${market(ticker)}/orderbook';

  static String candles(String ticker) => '${market(ticker)}/candles';

  // Practice
  static const practiceOrders = '/practice/orders';
  static const practicePortfolio = '/practice/portfolio';

  static String practicePosition(String ticker) =>
      '/practice/positions/${Uri.encodeComponent(ticker)}';

  static String closePracticePosition(String ticker) =>
      '${practicePosition(ticker)}/close';

  static const practiceActivity = '/practice/activity';

  static const notifications = '/notifications';
  static const readNotices = '$notifications/read';
  static const pushPreference = '$notifications/push';
  static String readNotification(String id) =>
      '$notifications/${Uri.encodeComponent(id)}/read';
  static const watchlist = '/watchlist';
  static String watch(String ticker) =>
      '$watchlist/${Uri.encodeComponent(ticker)}';

  // Alerts and push
  static const alerts = '/alerts';
  static String alert(String id) => '$alerts/${Uri.encodeComponent(id)}';
  static const devices = '/devices';

  // AI brief (Pro-gated on the server)
  static String aiBrief(String ticker) =>
      '/ai-brief/${Uri.encodeComponent(ticker)}';

  // Referrals and limits
  static const referrals = '/referrals';
  static const replaceInvite = '/referrals/code';
  static const redeemReferral = '/referrals/redeem';
  static const friendsLeaderboard = '/leaderboard/friends';
  static const friendSharing = '$friendsLeaderboard/sharing';
  static const limits = '/limits';
}

/// Where the user opened the Pro paywall from; passed as the route's
/// arguments and sent to analytics as a plain string (Sprint 5 spec §5).
enum PaywallSource {
  homeBanner('home_banner'),
  briefTeaser('brief_teaser'),
  customAlert('custom_alert'),
  profile('profile');

  PaywallSource(this.wire);

  final String wire;
}

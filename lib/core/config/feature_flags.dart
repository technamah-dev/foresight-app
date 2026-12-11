import 'package:foresight/core/config/flavor.dart';

/// Things that can be switched off remotely. Add a case, then handle it in
/// [FeatureFlagService.isEnabled].
enum Feature { realMoneyTrading }

/// Flags from `GET /config`. Everything defaults to off.
final class FeatureFlags {
  const FeatureFlags({this.realMoneyTrading = false});

  final bool realMoneyTrading;
}

/// Compile-time guard for Phase 2: the backend flag alone can never enable
/// real-money trading.
abstract final class RealMoneyGuard {
  /// Opt-in per build with `--dart-define=FORESIGHT_REAL_MONEY=true`.
  static const bool compiledIn = bool.fromEnvironment('FORESIGHT_REAL_MONEY');

  /// Prod stays locked in source until the Phase 2 launch is approved.
  static const bool prodUnlocked = false;

  static bool allows(
    Flavor flavor, {
    bool compiledIn = RealMoneyGuard.compiledIn,
    bool prodUnlocked = RealMoneyGuard.prodUnlocked,
  }) => compiledIn && (!flavor.isProd || prodUnlocked);
}

class FeatureFlagService {
  FeatureFlagService({required Flavor flavor, bool? realMoneyAllowedByBuild})
    : _realMoneyAllowedByBuild =
          realMoneyAllowedByBuild ?? RealMoneyGuard.allows(flavor);

  final bool _realMoneyAllowedByBuild;

  // TODO(backend): apply the flags returned by GET /config (out of scope
  // for Sprint 1; no sprint chosen yet).
  FeatureFlags remote = const FeatureFlags();

  bool isEnabled(Feature feature) => switch (feature) {
    Feature.realMoneyTrading =>
      _realMoneyAllowedByBuild && remote.realMoneyTrading,
  };
}

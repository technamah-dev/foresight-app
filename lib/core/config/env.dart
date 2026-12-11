import 'package:foresight/core/config/flavor.dart';

/// Per-flavour configuration. Holds no secrets: partner keys live only on the
/// backend.
final class Env {
  const Env({
    required this.flavor,
    required this.apiBaseUrl,
    required this.wsUrl,
    required this.useMockData,
  });

  // Placeholder hosts on the reserved `.invalid` TLD, which never resolves.
  // TODO(sprint-1): use the real API hosts once they are decided.
  factory Env.forFlavor(Flavor flavor) => switch (flavor) {
    Flavor.dev => Env(
      flavor: flavor,
      apiBaseUrl: Uri.parse('https://api.dev.foresight.invalid/v1'),
      wsUrl: Uri.parse('wss://api.dev.foresight.invalid/v1/ws'),
      useMockData: true,
    ),
    Flavor.staging => Env(
      flavor: flavor,
      apiBaseUrl: Uri.parse('https://api.staging.foresight.invalid/v1'),
      wsUrl: Uri.parse('wss://api.staging.foresight.invalid/v1/ws'),
      useMockData: false,
    ),
    Flavor.prod => Env(
      flavor: flavor,
      apiBaseUrl: Uri.parse('https://api.foresight.invalid/v1'),
      wsUrl: Uri.parse('wss://api.foresight.invalid/v1/ws'),
      useMockData: false,
    ),
  };

  final Flavor flavor;

  /// Our backend-for-frontend, versioned under /v1.
  final Uri apiBaseUrl;

  /// Realtime endpoint of the same backend.
  final Uri wsUrl;

  /// JSON fixtures instead of the network (dev only, until the backend exists).
  final bool useMockData;
}

import 'package:foresight/core/config/feature_flags.dart';
import 'package:foresight/data/models/json_reader.dart';

/// The legal texts of the Age and risk step, versioned on the server. Until
/// counsel provides them, the server sends `[TODO: ...]` placeholders.
final class LegalDisclosures {
  const LegalDisclosures({
    required this.version,
    required this.howContractsWork,
    required this.riskDisclosure,
  });

  factory LegalDisclosures.fromJson(Object? json) {
    final reader = JsonReader.of(json, 'disclosures');
    return LegalDisclosures(
      version: reader.required<String>('version'),
      howContractsWork: reader.required<String>('howContractsWork'),
      riskDisclosure: reader.required<String>('riskDisclosure'),
    );
  }

  final String version;
  final String howContractsWork;
  final String riskDisclosure;
}

/// What the app uses from `GET /config`.
final class AppConfig {
  const AppConfig({required this.featureFlags, required this.disclosures});

  factory AppConfig.fromJson(Object? json) {
    final reader = JsonReader.of(json, 'config');
    final flags = reader.object('featureFlags');
    return AppConfig(
      featureFlags: FeatureFlags(
        realMoneyTrading: flags.optional<bool>('realMoneyTrading') ?? false,
      ),
      disclosures: LegalDisclosures.fromJson(reader['disclosures']),
    );
  }

  final FeatureFlags featureFlags;
  final LegalDisclosures disclosures;
}

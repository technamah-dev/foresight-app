import 'package:foresight/core/config/feature_flags.dart';
import 'package:foresight/data/models/json_reader.dart';

/// The legal texts of the Age and risk step, versioned on the server. Until
/// counsel provides them, the server sends `[TODO: ...]` placeholders.
final class LegalDisclosures {
  const LegalDisclosures({
    required this.version,
    required this.howContractsWork,
    required this.riskDisclosure,
    this.subscriptionTerms,
  });

  factory LegalDisclosures.fromJson(Object? json) {
    final reader = JsonReader.of(json, 'disclosures');
    return LegalDisclosures(
      version: reader.required<String>('version'),
      howContractsWork: reader.required<String>('howContractsWork'),
      riskDisclosure: reader.required<String>('riskDisclosure'),
      subscriptionTerms: reader.optional<String>('subscriptionTerms'),
    );
  }

  final String version;
  final String howContractsWork;
  final String riskDisclosure;

  /// The Pro paywall's terms. Without them the paywall sells nothing.
  final String? subscriptionTerms;
}

/// What the app uses from `GET /config`.
final class AppConfig {
  const AppConfig({
    required this.featureFlags,
    required this.disclosures,
    this.attributionText,
    this.proProductIds = const <String>[],
  });

  factory AppConfig.fromJson(Object? json) {
    final reader = JsonReader.of(json, 'config');
    final flags = reader.object('featureFlags');
    return AppConfig(
      featureFlags: FeatureFlags(
        realMoneyTrading: flags.optional<bool>('realMoneyTrading') ?? false,
        marketSort: flags.optional<bool>('marketSort') ?? false,
      ),
      disclosures: LegalDisclosures.fromJson(reader['disclosures']),
      attributionText: reader.optional<String>('attributionText'),
      proProductIds: reader.strings('proProductIds'),
    );
  }

  final FeatureFlags featureFlags;
  final LegalDisclosures disclosures;

  /// The market data attribution, shown under market data when present.
  /// The app never writes its own.
  final String? attributionText;

  /// The store products the Pro paywall may sell; empty sells nothing.
  final List<String> proProductIds;
}

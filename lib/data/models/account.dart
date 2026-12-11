import 'package:foresight/data/models/json_reader.dart';

/// The risk disclosure the user must accept, and what they accepted.
final class Disclosures {
  const Disclosures({
    required this.currentVersion,
    this.acceptedVersion,
    this.acceptedAt,
  });

  factory Disclosures.fromJson(Object? json) {
    final reader = JsonReader.of(json, 'disclosures');
    return Disclosures(
      currentVersion: reader.required<String>('currentVersion'),
      acceptedVersion: reader.optional<String>('acceptedVersion'),
      acceptedAt: reader.optionalTimestamp('acceptedAt'),
    );
  }

  final String currentVersion;
  final String? acceptedVersion;
  final DateTime? acceptedAt;

  /// The server asks again whenever the version changes.
  bool get acceptedCurrent => acceptedVersion == currentVersion;
}

/// What the app needs from `GET /me`. Contact details are left out on
/// purpose: Sprint 5's profile adds them when it shows them.
final class Account {
  const Account({required this.isPro, required this.disclosures});

  factory Account.fromJson(Object? json) {
    final reader = JsonReader.of(json, 'account');
    return Account(
      isPro: reader.required<bool>('isPro'),
      disclosures: Disclosures.fromJson(reader['disclosures']),
    );
  }

  final bool isPro;
  final Disclosures disclosures;

  Account copyWith({Disclosures? disclosures}) =>
      Account(isPro: isPro, disclosures: disclosures ?? this.disclosures);
}

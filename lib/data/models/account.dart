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

/// A display name, as friends see it on the leaderboard (Sprint 5 spec §3).
abstract final class DisplayName {
  static const int minLength = 2;
  static const int maxLength = 30;

  /// Control characters, and the direction marks that could disguise a name.
  static final RegExp _hidden = RegExp(
    '[\u0000-\u001F\u007F-\u009F\u200E\u200F\u202A-\u202E'
    '\u2066-\u2069]',
  );

  /// The trimmed name, or null when it is too short, too long or holds a
  /// hidden character. The server has the last word.
  static String? normalize(String input) {
    final name = input.trim();
    final length = name.runes.length;
    if (length < minLength || length > maxLength || _hidden.hasMatch(name)) {
      return null;
    }
    return name;
  }
}

/// `GET /me`. The contact details are shown in Profile, never logged or sent
/// to analytics.
final class Account {
  const Account({
    required this.id,
    required this.region,
    required this.isPro,
    required this.disclosures,
    this.displayName,
    this.email,
    this.phone,
  });

  factory Account.fromJson(Object? json) {
    final reader = JsonReader.of(json, 'account');
    final id = reader.required<String>('id');
    if (!_id.hasMatch(id)) throw const FormatException('id is not an id');
    return Account(
      id: id,
      displayName: reader.optional<String>('displayName'),
      email: reader.optional<String>('email'),
      phone: reader.optional<String>('phone'),
      region: reader.required<String>('region'),
      isPro: reader.required<bool>('isPro'),
      disclosures: Disclosures.fromJson(reader['disclosures']),
    );
  }

  static final RegExp _id = RegExp(r'^[A-Za-z0-9_-]{1,64}$');

  /// Opaque: it names the user to RevenueCat, never the email or phone.
  final String id;

  /// Null until the user sets one.
  final String? displayName;
  final String? email;
  final String? phone;
  final String region;
  final bool isPro;
  final Disclosures disclosures;

  Account copyWith({Disclosures? disclosures, String? displayName}) => Account(
    id: id,
    displayName: displayName ?? this.displayName,
    email: email,
    phone: phone,
    region: region,
    isPro: isPro,
    disclosures: disclosures ?? this.disclosures,
  );
}

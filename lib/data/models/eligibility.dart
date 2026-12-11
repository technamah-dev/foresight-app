import 'package:foresight/data/models/json_reader.dart';

/// The server's answer to `POST /eligibility/check`. The server decides; the
/// app only reflects it. The region itself is not kept: no screen needs it.
final class Eligibility {
  const Eligibility({
    required this.practiceAllowed,
    required this.realMoneyAllowed,
    this.minimumAge = defaultMinimumAge,
    this.reasons = const <String>[],
  });

  factory Eligibility.fromJson(Object? json) {
    final reader = JsonReader.of(json, 'eligibility');
    final minimumAge = reader.optional<int>('minimumAge') ?? defaultMinimumAge;
    if (minimumAge < defaultMinimumAge || minimumAge > maximumMinimumAge) {
      throw const FormatException('minimumAge is out of range');
    }
    return Eligibility(
      practiceAllowed: reader.required<bool>('practiceAllowed'),
      realMoneyAllowed: reader.required<bool>('realMoneyAllowed'),
      minimumAge: minimumAge,
      reasons: reader.strings('reasons'),
    );
  }

  /// Build prompt §10: 18+, higher where a region requires it (e.g. 21+).
  static const defaultMinimumAge = 18;
  static const maximumMinimumAge = 25;

  final bool practiceAllowed;
  final bool realMoneyAllowed;
  final int minimumAge;

  /// Machine codes such as `real_money_not_available_in_region`.
  final List<String> reasons;
}

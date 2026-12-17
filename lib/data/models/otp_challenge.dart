import 'package:flutter/foundation.dart' show immutable;
import 'package:foresight/data/models/json_reader.dart';

enum OtpChannel { phone, email }

/// Where the sign-in code goes: a phone number in E.164 form, or an email.
/// `toString` never shows the value, so it cannot reach a log by accident.
@immutable
final class OtpDestination {
  const OtpDestination.phone(this.value) : channel = OtpChannel.phone;

  const OtpDestination.email(this.value) : channel = OtpChannel.email;

  final OtpChannel channel;
  final String value;

  /// For the screen only: the last four digits, or the first letter and the
  /// domain of an email.
  String get masked => switch (channel) {
    OtpChannel.phone when value.length > 4 =>
      '•••• ${value.substring(value.length - 4)}',
    OtpChannel.phone => value,
    OtpChannel.email => _maskEmail(value),
  };

  Map<String, Object?> toJson() => <String, Object?>{
    'channel': channel.name,
    'destination': value,
  };

  static String _maskEmail(String email) {
    final at = email.indexOf('@');
    if (at < 1) return '•••';
    return '${email[0]}•••${email.substring(at)}';
  }

  @override
  bool operator ==(Object other) =>
      other is OtpDestination &&
      other.channel == channel &&
      other.value == value;

  @override
  int get hashCode => Object.hash(channel, value);

  @override
  String toString() => 'OtpDestination(${channel.name})';
}

/// A sent code: where it went and when another may be asked for.
final class OtpChallenge {
  const OtpChallenge({required this.destination, required this.resendAfter});

  factory OtpChallenge.fromJson(OtpDestination destination, Object? json) {
    final seconds = JsonReader.of(
      json,
      'otp request',
    ).required<int>('resendAfterSeconds');
    if (seconds < 0) throw const FormatException('resendAfterSeconds');
    return OtpChallenge(
      destination: destination,
      resendAfter: Duration(seconds: seconds),
    );
  }

  final OtpDestination destination;
  final Duration resendAfter;
}

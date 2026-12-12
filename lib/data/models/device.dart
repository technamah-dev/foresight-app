/// Push registration (`POST /devices`, Sprint 5 spec §3).
library;

/// The platform a push token belongs to.
enum DevicePlatform { android, ios }

/// A push token, as Firebase Cloud Messaging hands it out. It identifies the
/// device, so it is never logged (the redactor masks any `token` key).
abstract final class PushToken {
  /// Printable ASCII without spaces, at most 4 KiB.
  static final RegExp _token = RegExp(r'^[\x21-\x7E]{1,4096}$');

  static bool isValid(String token) => _token.hasMatch(token);
}

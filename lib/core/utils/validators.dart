/// Input checks shared by the view models. Pure functions without state.
abstract final class Validators {
  static final RegExp _email = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');

  // E.164: a plus, a country code that does not start with 0, and at most 15
  // digits in all.
  static final RegExp _e164 = RegExp(r'^\+[1-9]\d{6,14}$');

  static final RegExp _code = RegExp(r'^\d{6}$');

  static final RegExp _nonDigits = RegExp(r'\D');

  /// The BFF's ticker pattern: upper-case letters, digits, dot, dash and
  /// underscore, starting with a letter or digit, at most 100 characters.
  static final RegExp _marketTicker = RegExp(r'^[A-Z0-9][A-Z0-9._-]{0,99}$');

  static const int _maxEmailLength = 254;

  static bool isEmail(String value) {
    final trimmed = value.trim();
    return trimmed.length <= _maxEmailLength && _email.hasMatch(trimmed);
  }

  static bool isE164Phone(String value) => _e164.hasMatch(value);

  /// The six-digit sign-in code.
  static bool isOtpCode(String value) => _code.hasMatch(value);

  /// A market ticker as the server spells it, e.g. `KXCPI-27JAN-T0.3`. Checked
  /// before a ticker from a route or a response goes into a request path.
  static bool isMarketTicker(String value) => _marketTicker.hasMatch(value);

  /// Joins a country code such as `+91` and a local number, keeping digits.
  static String toE164(String countryCode, String number) =>
      '+${countryCode.replaceAll(_nonDigits, '')}'
      '${number.replaceAll(_nonDigits, '')}';

  /// Whole years from [dateOfBirth] to [today], comparing dates only. Someone
  /// born on 29 February turns a year older on 1 March in common years.
  static int ageOn(DateTime dateOfBirth, DateTime today) {
    var age = today.year - dateOfBirth.year;
    final birthdayPassed =
        today.month > dateOfBirth.month ||
        (today.month == dateOfBirth.month && today.day >= dateOfBirth.day);
    if (!birthdayPassed) age--;
    return age;
  }
}

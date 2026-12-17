import 'package:foresight/data/models/points.dart';
import 'package:foresight/data/models/price.dart';
import 'package:intl/intl.dart';

/// How market numbers and times read on screen. en_US is the only locale.
abstract final class Formatters {
  static const _locale = 'en_US';

  /// A chance in whole percent: "42%".
  static String chance(Price price) => '${price.percent}%';

  /// A contract price as a whole number with no currency symbol: "41".
  /// Practice mode never shows money (Sprint 3 spec, S3-1).
  static String price(Price price) => '${price.percent}';

  /// A change in chance in whole percentage points, rounded half away from
  /// zero: 300 ten-thousandths is 3, −250 is −3.
  static int changePoints(int tenThousandths) =>
      tenThousandths.sign * ((tenThousandths.abs() + 50) ~/ 100);

  /// A number of contracts, compact: "18K", "1.2M".
  static String quantity(Quantity quantity) =>
      NumberFormat.compact(locale: _locale).format(quantity.whole);

  /// Practice points with thousands separators: "10,000" when whole, else
  /// two places, "9,979.60". A loss keeps its minus sign: "-1.50".
  static String points(Points points) {
    final hundredths = points.hundredths.abs();
    final whole = NumberFormat.decimalPattern(_locale)
        .format(hundredths ~/ 100);
    final fraction = hundredths % 100;
    final sign = points.isNegative ? '-' : '';
    return fraction == 0
        ? '$sign$whole'
        : '$sign$whole.${fraction.toString().padLeft(2, '0')}';
  }

  /// A whole number of contracts with thousands separators: "1,250".
  static String count(int count) =>
      NumberFormat.decimalPattern(_locale).format(count);

  /// A day in the device's time zone: "Jan 13, 2027".
  static String date(DateTime time) =>
      DateFormat.yMMMd(_locale).format(time.toLocal());

  /// A calendar day as given, with no time zone, such as a brief's key
  /// date: "Jan 15, 2027". Converting it would move it a day west of UTC.
  static String day(DateTime day) => DateFormat.yMMMd(_locale).format(day);

  /// A time of day in the device's time zone: "7:55 PM".
  static String time(DateTime time) =>
      DateFormat.jm(_locale).format(time.toLocal());

  /// A moment in the device's time zone: "Jan 13, 2027 7:55 PM".
  static String dateTime(DateTime time) =>
      DateFormat.yMMMd(_locale).add_jm().format(time.toLocal());
}

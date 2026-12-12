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

  /// A day in the device's time zone: "Jan 13, 2027".
  static String date(DateTime time) =>
      DateFormat.yMMMd(_locale).format(time.toLocal());

  /// A moment in the device's time zone: "Jan 13, 2027 7:55 PM".
  static String dateTime(DateTime time) =>
      DateFormat.yMMMd(_locale).add_jm().format(time.toLocal());
}

import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/formatters.dart';
import 'package:foresight/data/models/price.dart';
import 'package:intl/intl.dart';

void main() {
  test('a chance is whole percent, rounded half up', () {
    expect(Formatters.chance(Price(4200)), '42%');
    expect(Formatters.chance(Price(4150)), '42%');
    expect(Formatters.chance(Price(4149)), '41%');
    expect(Formatters.chance(Price.zero), '0%');
    expect(Formatters.chance(Price.one), '100%');
  });

  test('a price is a whole number with no currency symbol', () {
    expect(Formatters.price(Price(4100)), '41');
    expect(Formatters.price(Price(4150)), '42');
    expect(Formatters.price(Price(4149)), '41');
    expect(Formatters.price(Price.zero), '0');
    expect(Formatters.price(Price.one), '100');
    for (final symbol in <String>[r'$', '¢', '₹', '.']) {
      expect(Formatters.price(Price(4150)), isNot(contains(symbol)));
    }
  });

  test('a change is whole points, rounded half away from zero', () {
    expect(Formatters.changePoints(300), 3);
    expect(Formatters.changePoints(250), 3);
    expect(Formatters.changePoints(249), 2);
    expect(Formatters.changePoints(-250), -3);
    expect(Formatters.changePoints(-49), 0);
    expect(Formatters.changePoints(0), 0);
  });

  test('quantities are compact whole contracts', () {
    // intl's compact form keeps three significant digits.
    expect(Formatters.quantity(Quantity.parse('18250.00', 'volume')), '18.3K');
    expect(
      Formatters.quantity(Quantity.parse('1250000.00', 'volume')),
      '1.25M',
    );
    expect(Formatters.quantity(Quantity.parse('999.99', 'volume')), '999');
    expect(Formatters.quantity(Quantity.whole(0)), '0');
  });

  test('times read in the device time zone', () {
    final time = DateTime.utc(2027, 1, 13, 13, 25);

    expect(Formatters.dateTime(time), contains('2027'));

    expect(
      Formatters.dateTime(time),
      DateFormat.yMMMd('en_US').add_jm().format(time.toLocal()),
    );
  });

  test('dates read in the device time zone, with no time', () {
    final time = DateTime.utc(2027, 1, 13, 13, 25);

    expect(
      Formatters.date(time),
      DateFormat.yMMMd('en_US').format(time.toLocal()),
    );
    expect(Formatters.date(time), contains('2027'));
    expect(Formatters.date(time), isNot(contains(':')));
  });
}

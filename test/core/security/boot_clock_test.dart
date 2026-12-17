import 'dart:io' show Platform;

import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/security/boot_clock.dart';

void main() {
  group('bootClockId', () {
    test('CLOCK_BOOTTIME on Android and Linux', () {
      expect(bootClockId('android'), 7);
      expect(bootClockId('linux'), 7);
    });

    test('CLOCK_MONOTONIC on Apple platforms', () {
      expect(bootClockId('ios'), 6);
      expect(bootClockId('macos'), 6);
    });

    test('none elsewhere', () {
      expect(bootClockId('windows'), isNull);
      expect(bootClockId('fuchsia'), isNull);
    });
  });

  // These read the real clock of the machine running the tests.
  group('readBootClock', () {
    test('reads this machine and counts real time', () async {
      final before = readBootClock();
      await Future<void>.delayed(const Duration(milliseconds: 30));
      final after = readBootClock();

      expect(before, isNotNull);
      expect(before, greaterThan(Duration.zero));
      final elapsed = after! - before!;
      expect(elapsed, greaterThanOrEqualTo(const Duration(milliseconds: 25)));
      expect(elapsed, lessThan(const Duration(seconds: 5)));
    });

    test('matches the platform clock id', () {
      final clockId = bootClockId(Platform.operatingSystem)!;

      final viaPlatform = readBootClock()!;
      final direct = readClock(clockId)!;

      expect(direct - viaPlatform, lessThan(const Duration(seconds: 1)));
    });

    test('is null on a platform without one', () {
      expect(readBootClock('windows'), isNull);
    });

    test('a clock the system refuses reads as null', () {
      expect(readClock(9999), isNull);
    });
  });
}

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/security/redactor.dart';
import 'package:foresight/core/utils/logger.dart';

typedef _Line = ({LogLevel level, String message});

void main() {
  late List<_Line> lines;

  setUp(() => lines = <_Line>[]);

  RedactingLogger build({LogLevel? minLevel}) => RedactingLogger(
    minLevel: minLevel,
    sink: (level, message) => lines.add((level: level, message: message)),
  );

  void everyLevel(AppLogger logger) {
    logger
      ..debug('d')
      ..info('i')
      ..warning('w')
      ..error('e');
  }

  test('writes every level at debug', () {
    everyLevel(build(minLevel: LogLevel.debug));

    expect(lines, <_Line>[
      (level: LogLevel.debug, message: 'd'),
      (level: LogLevel.info, message: 'i'),
      (level: LogLevel.warning, message: 'w'),
      (level: LogLevel.error, message: 'e'),
    ]);
  });

  test('drops lines below the minimum level', () {
    everyLevel(build(minLevel: LogLevel.info));
    expect(lines.map((line) => line.message), <String>['i', 'w', 'e']);

    lines.clear();
    everyLevel(build(minLevel: LogLevel.error));
    expect(lines.map((line) => line.message), <String>['e']);
  });

  test('defaults to debug here and to warning in release builds', () {
    expect(build().minLevel, kReleaseMode ? LogLevel.warning : LogLevel.debug);

    // The release default, injected.
    everyLevel(build(minLevel: LogLevel.warning));
    expect(lines.map((line) => line.message), <String>['w', 'e']);
  });

  test('redacts every message', () {
    build().info('signed in as sample@example.com with Bearer abc');

    expect(
      lines.single.message,
      'signed in as ${Redactor.mask} with Bearer ${Redactor.mask}',
    );
  });

  test('renders an error as its type and its redacted text', () {
    build().warning(
      'lookup failed',
      error: StateError('no account for sample@example.com'),
    );

    expect(
      lines.single.message,
      'lookup failed | StateError: Bad state: no account for ${Redactor.mask}',
    );
  });

  test('appends the redacted stack trace only at debug', () {
    final trace = StackTrace.fromString('#0 main (file:///a.dart:1:1) otp=12');

    build(minLevel: LogLevel.debug).error('boom', stackTrace: trace);
    build(minLevel: LogLevel.info).error('boom', stackTrace: trace);

    expect(lines.map((line) => line.message), <String>[
      'boom\n#0 main (file:///a.dart:1:1) otp=${Redactor.mask}',
      'boom',
    ]);
  });

  test('the default sink writes through dart:developer', () {
    expect(() => everyLevel(RedactingLogger()), returnsNormally);
  });

  test('SilentLogger writes nothing and never throws', () {
    expect(
      () => const SilentLogger()
        ..debug('d')
        ..info('i')
        ..warning('w', error: StateError('x'), stackTrace: StackTrace.empty)
        ..error('e', error: StateError('x'), stackTrace: StackTrace.empty),
      returnsNormally,
    );
  });
}

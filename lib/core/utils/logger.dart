import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';
import 'package:foresight/core/security/redactor.dart';

/// Log levels. Release builds keep [warning] and [error] only.
enum LogLevel { debug, info, warning, error }

/// The app's single logger. Implementations redact tokens, OTPs, emails,
/// phone numbers, ids and location before anything is written, but callers
/// still never pass personal data or tokens on purpose.
abstract interface class AppLogger {
  void debug(String message);

  void info(String message);

  void warning(String message, {Object? error, StackTrace? stackTrace});

  void error(String message, {Object? error, StackTrace? stackTrace});
}

/// Writes nothing. For tests and for code that runs before the logger exists.
final class SilentLogger implements AppLogger {
  const SilentLogger();

  @override
  void debug(String message) {}

  @override
  void info(String message) {}

  @override
  void warning(String message, {Object? error, StackTrace? stackTrace}) {}

  @override
  void error(String message, {Object? error, StackTrace? stackTrace}) {}
}

/// Where a [RedactingLogger] writes its already-redacted lines.
typedef LogSink = void Function(LogLevel level, String message);

/// The app's logger: drops lines below [minLevel] and redacts every line
/// before it reaches the sink.
final class RedactingLogger implements AppLogger {
  RedactingLogger({
    Redactor redactor = const Redactor(),
    LogLevel? minLevel,
    LogSink? sink,
  }) : _redactor = redactor,
       minLevel = minLevel ?? (kReleaseMode ? LogLevel.warning : LogLevel.debug),
       _sink = sink ?? _developerSink;

  final Redactor _redactor;
  final LogSink _sink;

  /// Lines below this level are dropped.
  final LogLevel minLevel;

  static void _developerSink(LogLevel level, String message) {
    developer.log(message, name: 'foresight', level: _developerLevel(level));
  }

  // The `package:logging` level values that dart:developer understands.
  static int _developerLevel(LogLevel level) => switch (level) {
    LogLevel.debug => 500,
    LogLevel.info => 800,
    LogLevel.warning => 900,
    LogLevel.error => 1000,
  };

  @override
  void debug(String message) => _write(LogLevel.debug, message);

  @override
  void info(String message) => _write(LogLevel.info, message);

  @override
  void warning(String message, {Object? error, StackTrace? stackTrace}) =>
      _write(LogLevel.warning, message, error: error, stackTrace: stackTrace);

  @override
  void error(String message, {Object? error, StackTrace? stackTrace}) =>
      _write(LogLevel.error, message, error: error, stackTrace: stackTrace);

  void _write(
    LogLevel level,
    String message, {
    Object? error,
    StackTrace? stackTrace,
  }) {
    if (level.index < minLevel.index) return;
    final line = StringBuffer(_redactor.redact(message));
    if (error != null) {
      final type = error.runtimeType;
      line.write(' | $type: ${_redactor.redact(error.toString())}');
    }
    if (stackTrace != null && minLevel == LogLevel.debug) {
      line.write('\n${_redactor.redact(stackTrace.toString())}');
    }
    _sink(level, line.toString());
  }
}

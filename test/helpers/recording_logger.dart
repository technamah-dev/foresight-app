import 'package:foresight/core/utils/logger.dart';

typedef LogRecord = ({LogLevel level, String message, Object? error});

/// Records every call **without** redaction, so a test can assert exactly
/// what a component tried to log (and that no secret was in it).
class RecordingLogger implements AppLogger {
  final List<LogRecord> records = <LogRecord>[];

  /// Every message, plus the text of every error, in one list.
  List<String> get lines => <String>[
    for (final record in records) ...<String>[
      record.message,
      if (record.error != null) '${record.error}',
    ],
  ];

  List<String> messagesAt(LogLevel level) => <String>[
    for (final record in records)
      if (record.level == level) record.message,
  ];

  @override
  void debug(String message) =>
      records.add((level: LogLevel.debug, message: message, error: null));

  @override
  void info(String message) =>
      records.add((level: LogLevel.info, message: message, error: null));

  @override
  void warning(String message, {Object? error, StackTrace? stackTrace}) =>
      records.add((level: LogLevel.warning, message: message, error: error));

  @override
  void error(String message, {Object? error, StackTrace? stackTrace}) =>
      records.add((level: LogLevel.error, message: message, error: error));
}

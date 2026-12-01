/// How important a log message is.
enum LogLevel { debug, info, warning, error }

/// A single message shown in the console.
class LogEntry {
  LogEntry({
    required this.level,
    required this.message,
    DateTime? time,
    this.error,
    this.stackTrace,
    this.tag,
  }) : time = time ?? DateTime.now();

  final LogLevel level;
  final String message;
  final DateTime time;
  final Object? error;
  final StackTrace? stackTrace;

  /// Optional short label shown next to the level, for example `route`.
  final String? tag;

  @override
  String toString() {
    final tagText = tag == null ? '' : ' [$tag]';
    final buffer = StringBuffer(
      '[${time.toIso8601String()}] ${level.name.toUpperCase()}$tagText: $message',
    );
    if (error != null) buffer.write('\nError: $error');
    if (stackTrace != null) buffer.write('\n$stackTrace');
    return buffer.toString();
  }
}

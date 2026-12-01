import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';

import 'log_entry.dart';

/// Stores log entries and notifies the console UI when they change.
///
/// Use the shared [DebugConsole.instance], or create your own and pass it
/// to `DebugConsoleOverlay(console: ...)`.
class DebugConsole extends ChangeNotifier {
  DebugConsole({this.maxEntries = 1000});

  /// The shared console used by default.
  static final DebugConsole instance = DebugConsole();

  /// Oldest entries are removed once this limit is reached.
  int maxEntries;

  final List<LogEntry> _entries = [];
  bool _notifyScheduled = false;

  /// All stored entries, oldest first.
  UnmodifiableListView<LogEntry> get entries => UnmodifiableListView(_entries);

  /// Adds a message to the console.
  void log(
    String message, {
    LogLevel level = LogLevel.debug,
    Object? error,
    StackTrace? stackTrace,
  }) {
    _entries.add(LogEntry(
      level: level,
      message: message,
      error: error,
      stackTrace: stackTrace,
    ));
    if (_entries.length > maxEntries) {
      _entries.removeRange(0, _entries.length - maxEntries);
    }
    _scheduleNotify();
  }

  void d(String message) => log(message);
  void i(String message) => log(message, level: LogLevel.info);
  void w(String message) => log(message, level: LogLevel.warning);
  void e(String message, [Object? error, StackTrace? stackTrace]) =>
      log(message, level: LogLevel.error, error: error, stackTrace: stackTrace);

  /// Removes all entries.
  void clear() {
    _entries.clear();
    _scheduleNotify();
  }

  /// All entries as plain text, for copying or sharing.
  String export() => _entries.join('\n');

  // Logs can arrive while Flutter is building widgets (for example a print()
  // inside build). Notifying right away would call setState during a build,
  // so updates are batched into a microtask instead.
  void _scheduleNotify() {
    if (_notifyScheduled) return;
    _notifyScheduled = true;
    scheduleMicrotask(() {
      _notifyScheduled = false;
      notifyListeners();
    });
  }

  /// Runs [body] (usually `runApp`) and sends print() output, Flutter
  /// framework errors and uncaught errors to the console.
  ///
  /// ```dart
  /// void main() {
  ///   DebugConsole.runGuarded(() => runApp(const MyApp()));
  /// }
  /// ```
  static void runGuarded(void Function() body, {DebugConsole? console}) {
    final target = console ?? instance;

    runZonedGuarded(
      () {
        final previousOnError = FlutterError.onError;
        FlutterError.onError = (details) {
          target.e(
              details.exceptionAsString(), details.exception, details.stack);
          previousOnError?.call(details);
        };
        body();
      },
      (error, stack) => target.e('Uncaught error', error, stack),
      zoneSpecification: ZoneSpecification(
        print: (self, parent, zone, line) {
          parent.print(zone, line); // keep normal terminal output
          target.log(line);
        },
      ),
    );
  }
}

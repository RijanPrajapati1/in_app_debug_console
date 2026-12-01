import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'log_entry.dart';
import 'network_entry.dart';
import 'platform/network_capture.dart';
import 'route_observer.dart';

/// Stores logs and network requests and notifies the console UI when they
/// change.
///
/// Use the shared [DebugConsole.instance], or create your own and pass it
/// to `DebugConsoleOverlay(console: ...)`.
class DebugConsole extends ChangeNotifier {
  DebugConsole({this.maxEntries = 1000, this.maxNetworkEntries = 300});

  /// The shared console used by default.
  static final DebugConsole instance = DebugConsole();

  /// Oldest logs are removed once this limit is reached.
  int maxEntries;

  /// Oldest requests are removed once this limit is reached.
  int maxNetworkEntries;

  final List<LogEntry> _entries = [];
  final List<NetworkEntry> _network = [];
  bool _notifyScheduled = false;

  /// All stored log entries, oldest first.
  UnmodifiableListView<LogEntry> get entries => UnmodifiableListView(_entries);

  /// All stored network requests, oldest first.
  UnmodifiableListView<NetworkEntry> get network =>
      UnmodifiableListView(_network);

  // ---------------------------------------------------------------------------
  // Logs
  // ---------------------------------------------------------------------------

  /// Adds a message to the console.
  void log(
    String message, {
    LogLevel level = LogLevel.debug,
    Object? error,
    StackTrace? stackTrace,
    String? tag,
  }) {
    _entries.add(
      LogEntry(
        level: level,
        message: message,
        error: error,
        stackTrace: stackTrace,
        tag: tag,
      ),
    );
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

  /// Removes all log entries.
  void clear() {
    _entries.clear();
    _scheduleNotify();
  }

  /// All log entries as plain text, for copying or sharing.
  String export() => _entries.join('\n');

  // ---------------------------------------------------------------------------
  // Network
  // ---------------------------------------------------------------------------

  /// Adds a request. Call [updateNetworkEntry] after changing it.
  ///
  /// Requests made with `dart:io` (package:http, Dio, images) are added
  /// automatically once [captureNetwork] has been called.
  void addNetworkEntry(NetworkEntry entry) {
    _network.add(entry);
    if (_network.length > maxNetworkEntries) {
      _network.removeRange(0, _network.length - maxNetworkEntries);
    }
    _scheduleNotify();
  }

  /// Tells the UI that [entry] changed.
  void updateNetworkEntry(NetworkEntry entry) => _scheduleNotify();

  /// Removes all network requests.
  void clearNetwork() {
    _network.clear();
    _scheduleNotify();
  }

  /// All network requests as plain text.
  String exportNetwork() => _network.join('\n${'-' * 40}\n');

  /// Records every HTTP request made through `dart:io`'s HttpClient, which
  /// package:http, Dio and Image.network use on Android, iOS and desktop.
  /// Does nothing on the web.
  void captureNetwork() => installNetworkCapture(this);

  // ---------------------------------------------------------------------------
  // Routes
  // ---------------------------------------------------------------------------

  /// Logs screen changes. Add it to `MaterialApp.navigatorObservers`.
  late final NavigatorObserver navigatorObserver = DebugConsoleRouteObserver(
    this,
  );

  // ---------------------------------------------------------------------------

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
  /// framework errors and uncaught errors to the console. When
  /// [captureNetwork] is true, HTTP requests are recorded too.
  ///
  /// ```dart
  /// void main() {
  ///   DebugConsole.runGuarded(() => runApp(const MyApp()));
  /// }
  /// ```
  static void runGuarded(
    void Function() body, {
    DebugConsole? console,
    bool captureNetwork = kDebugMode,
  }) {
    final target = console ?? instance;
    if (captureNetwork) target.captureNetwork();

    runZonedGuarded(
      () {
        final previousOnError = FlutterError.onError;
        FlutterError.onError = (details) {
          target.e(
            details.exceptionAsString(),
            details.exception,
            details.stack,
          );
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
